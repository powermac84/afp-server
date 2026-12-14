#import "Core.h"
#include <dirent.h>
#include <grp.h>
#include <pwd.h>
#include <poll.h>

static NSString *Canonical(NSString *p){return [[S(p)stringByStandardizingPath]stringByResolvingSymlinksInPath];}
static BOOL Beneath(NSString *p,NSString *root){return [p isEqualToString:root]||[p hasPrefix:[root stringByAppendingString:@"/"]];}
static BOOL ProtectedPath(NSString *path,uid_t user){
    struct passwd *pw=getpwuid(user);if(!pw)Fail(@"Cannot identify the account whose folder access is needed.");
    NSString *home=Canonical([NSString stringWithUTF8String:pw->pw_dir]),*p=Canonical(path);
    for(NSString *part in @[@"Downloads",@"Desktop",@"Documents",@"Library/Mobile Documents",@"Library/CloudStorage"])
        if(Beneath(p,[home stringByAppendingPathComponent:part]))return YES;
    // A selected share may be inside another standard local account's home.
    NSArray *parts=p.pathComponents;
    if(parts.count>=4&&[parts[1]isEqualToString:@"Users"]){
        if([@[@"Downloads",@"Desktop",@"Documents"]containsObject:parts[3]])return YES;
        if(parts.count>=5&&[parts[3]isEqualToString:@"Library"]&&[@[@"Mobile Documents",@"CloudStorage"]containsObject:parts[4]])return YES;
    }
    return NO;
}
BOOL AFPConfigNeedsFolderAccess(NSString *config,uid_t user){
    for(NSDictionary *s in [[[AFPConfig alloc]initWithText:ReadText(config)]shares])
        if(ProtectedPath(s[@"path"],user))return YES;
    return NO;
}
static void RequireProtectedGrantCoverage(NSArray *scopes,NSArray *shares,uid_t user){
    NSMutableSet *granted=[NSMutableSet set];for(NSURL *url in scopes)[granted addObject:Canonical(url.path)];
    for(NSDictionary *share in shares)if(ProtectedPath(share[@"path"],user)&&![granted containsObject:Canonical(share[@"path"])])
        Fail([NSString stringWithFormat:@"Grant folder access for every protected share before starting. Missing: %@",S(share[@"path"])]);
}
// Transfer only user-selected grants for exact configured shares. Resolving a
// moved bookmark never rewrites a server path or authorizes an unrelated folder.
NSArray *AFPResolveFolderGrants(NSArray *records,NSArray *shares){
    if(![records isKindOfClass:[NSArray class]]||[records count]>64)Fail(@"Invalid folder grants.");
    NSMutableSet *allowed=[NSMutableSet set],*seen=[NSMutableSet set];
    for(NSDictionary *s in shares)[allowed addObject:Canonical(s[@"path"])];
    NSMutableArray *urls=[NSMutableArray array];
    @try{for(id item in records){
        if(![item isKindOfClass:[NSDictionary class]])Fail(@"Invalid folder grant record.");
        NSString *path=Canonical(item[@"path"]),*encoded=S(item[@"bookmark"]);
        if(![allowed containsObject:path]||[seen containsObject:path]||![encoded length]||[encoded length]>524288)Fail(@"Folder grants must identify distinct configured shares.");
        NSData *data=[[NSData alloc]initWithBase64EncodedString:encoded options:0];if(![data length])Fail(@"The folder grant is damaged. Grant access again.");
        BOOL stale=NO;NSError *error=nil;
        NSURL *url=[NSURL URLByResolvingBookmarkData:data options:NSURLBookmarkResolutionWithoutUI|NSURLBookmarkResolutionWithoutMounting relativeToURL:nil bookmarkDataIsStale:&stale error:&error];
        if(!url||!url.isFileURL||stale||![Canonical(url.path)isEqualToString:path])Fail(@"A folder grant expired or its folder moved. Select the configured folder again in Shares.");
        // Unprotected URLs may return NO here. Real directory/EA probes below
        // establish access; this Boolean alone never establishes success.
        [url startAccessingSecurityScopedResource];[urls addObject:url];[seen addObject:path];
    }return urls;}@catch(NSException *e){for(NSURL *url in urls)[url stopAccessingSecurityScopedResource];@throw;}
}
NSDictionary *AFPProbeFolder(NSString *path,BOOL writeTest){
    int directory=-1,file=-1;DIR *listing=NULL;BOOL created=NO;
    NSString *name=[@".afp-access-check-"stringByAppendingString:[[NSUUID UUID]UUIDString]];
    @try{
        directory=open(path.fileSystemRepresentation,O_RDONLY|O_DIRECTORY|O_NOFOLLOW|O_CLOEXEC);
        if(directory<0)Fail([NSString stringWithFormat:@"Cannot open share %@: %s",path,strerror(errno)]);
        listing=fdopendir(dup(directory));if(!listing)Fail(@"Cannot enumerate the selected share.");
        errno=0;while(readdir(listing)){}if(errno)Fail(@"Cannot read the selected share directory.");
        if(flistxattr(directory,NULL,0,0)<0)Fail([NSString stringWithFormat:@"Cannot read extended attributes in %@: %s",path,strerror(errno)]);
        if(writeTest){
            file=openat(directory,name.fileSystemRepresentation,O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC,0600);
            if(file<0)Fail([NSString stringWithFormat:@"Cannot create a temporary access check in %@: %s",path,strerror(errno)]);created=YES;
            const char value[]="AFP folder access check";
            if(fsetxattr(file,"org.local.afpserver.access-check",value,sizeof value,0,0))Fail([NSString stringWithFormat:@"Cannot write extended attributes in %@: %s",path,strerror(errno)]);
            if(unlinkat(directory,name.fileSystemRepresentation,0))Fail(@"Cannot remove the temporary folder access check.");created=NO;
        }
        return @{@"ok":@YES,@"path":path,@"uid":@(geteuid()),@"directoryRead":@YES,@"extendedAttributesRead":@YES,@"temporaryWriteAndEA":@(writeTest)};
    }@finally{if(file>=0)close(file);if(created&&directory>=0)unlinkat(directory,name.fileSystemRepresentation,0);if(listing)closedir(listing);if(directory>=0)close(directory);}
}
// This separate native child adopts the actual account and groups before
// resolving its grants and probing. A root-only check would give false results.
int AFPFolderProbeMain(uid_t user){
    NSArray *scopes=nil;NSDictionary *result=nil;
    @try{
        if(geteuid()!=0||user<500)Fail(@"Launch this access check through the authorized helper.");
        NSData *data=[[NSFileHandle fileHandleWithStandardInput]readDataToEndOfFile];if(data.length>4000000)Fail(@"Folder access request is too large.");
        NSDictionary *r=[NSJSONSerialization JSONObjectWithData:data options:0 error:NULL];if(![r isKindOfClass:[NSDictionary class]])Fail(@"Invalid folder access request.");
        struct passwd *pw=getpwuid(user);if(!pw)Fail(@"The sharing account was not found.");
        gid_t group=pw->pw_gid;NSString *name=[NSString stringWithUTF8String:pw->pw_name];
        if(initgroups(name.UTF8String,group)||setgid(group)||setuid(user)||geteuid()!=user||getuid()!=user)Fail(@"Cannot establish the sharing account's permissions for the check.");
        NSArray *shares=r[@"shares"];scopes=AFPResolveFolderGrants(r[@"folderAccess"],shares);RequireProtectedGrantCoverage(scopes,shares,user);
        NSMutableArray *checks=[NSMutableArray array];
        for(NSURL *url in scopes){
            BOOL write=YES;for(NSDictionary *s in shares)if([Canonical(s[@"path"])isEqualToString:Canonical(url.path)])write=![@[@"yes",@"true",@"on",@"1"]containsObject:[S(s[@"options"][@"read only"])lowercaseString]];
            [checks addObject:AFPProbeFolder(url.path,write)];
        }
        result=@{@"ok":@YES,@"checks":checks};
    }@catch(NSException *e){result=@{@"ok":@NO,@"error":S(e.reason)};}@finally{for(NSURL *url in scopes)[url stopAccessingSecurityScopedResource];}
    puts([JSON(result)UTF8String]);return [result[@"ok"]boolValue]?0:1;
}

@interface AFPFolderSession : NSObject
@property NSString *directory;
@property NSString *config;
@property int stopFD;
@property BOOL finished;
@property NSDictionary *completion;
@end
@implementation AFPFolderSession
- (instancetype)init{if((self=[super init]))_stopFD=-1;return self;}
@end
static AFPFolderSession *folderSession;
BOOL AFPForegroundServerActive(void){@synchronized([AFPFolderSession class]){return folderSession&&!folderSession.finished;}}
NSDictionary *AFPStopForegroundServer(void){
    AFPFolderSession *s;@synchronized([AFPFolderSession class]){s=folderSession;}
    if(!s||s.finished)return @{@"ok":@YES,@"message":@"No app-managed server session is active.",@"output":@""};
    @synchronized(s){if(s.stopFD>=0){const char stop[]="stop\n";if(write(s.stopFD,stop,sizeof stop-1)!=sizeof stop-1)return @{@"ok":@NO,@"message":@"Could not send the stop request.",@"output":@"The app remains open."};}}
    NSDate *until=[NSDate dateWithTimeIntervalSinceNow:30];while(!s.finished&&until.timeIntervalSinceNow>0)[NSThread sleepForTimeInterval:0.1];
    BOOL ok=s.finished&&[s.completion[@"ok"]boolValue];
    return @{@"ok":@(ok),@"message":ok?@"App-managed AFP server stopped.":@"The server did not confirm a clean stop. The app remains open.",@"output":S(s.completion[@"message"])};
}
static NSDictionary *StartForegroundSession(NSDictionary *request){
    if(geteuid()==0)Fail(@"Start the folder-access server from the normal app account.");
    if(AFPForegroundServerActive()){
        if(![S(request[@"action"])isEqualToString:@"restart"])return @{@"ok":@YES,@"message":@"The app-managed server is already running.",@"output":@""};
        AFPFolderSession *previous;@synchronized([AFPFolderSession class]){previous=folderSession;}
        if(![previous.config isEqualToString:Canonical(request[@"config"])])Fail(@"The active app-managed server uses another configuration. Select its configuration before restarting.");
        // Reject expired/missing grants before interrupting our existing
        // session. The authorized UID probe still runs again in the helper.
        NSArray *urls=nil;
        @try {
            AFPConfig *cfg=[[AFPConfig alloc]initWithText:ReadText(previous.config)];[cfg validate];
            urls=AFPResolveFolderGrants(request[@"folderAccess"],cfg.shares);RequireProtectedGrantCoverage(urls,cfg.shares,getuid());
            for(NSURL *url in urls)AFPProbeFolder(url.path,NO);
        } @finally {for(NSURL *url in urls)[url stopAccessingSecurityScopedResource];}
        NSDictionary *stopped=AFPStopForegroundServer();if(![stopped[@"ok"]boolValue])return stopped;
    }
    AFPFolderSession *s=[AFPFolderSession new];NSError *error=nil;NSFileManager *fm=[NSFileManager defaultManager];
    s.config=Canonical(request[@"config"]);
    s.directory=[[NSTemporaryDirectory()stringByAppendingPathComponent:[@"afp-folder-session-"stringByAppendingString:[[NSUUID UUID]UUIDString]]]stringByResolvingSymlinksInPath];
    if(![fm createDirectoryAtPath:s.directory withIntermediateDirectories:NO attributes:@{NSFilePosixPermissions:@0700}error:&error])Fail(S(error.localizedDescription));
    @try{
        NSString *fifo=[s.directory stringByAppendingPathComponent:@"stop.fifo"];
        if(mkfifo(fifo.fileSystemRepresentation,0600)||(s.stopFD=open(fifo.fileSystemRepresentation,O_RDWR|O_NONBLOCK|O_NOFOLLOW|O_CLOEXEC))<0)Fail(@"Cannot create the private server stop channel.");
        for(NSString *name in @[@"status.json",@"server.log"])if(![fm createFileAtPath:[s.directory stringByAppendingPathComponent:name]contents:[NSData data]attributes:@{NSFilePosixPermissions:@0600}])Fail(@"Cannot create private server status files.");
        NSMutableDictionary *payload=[request mutableCopy];payload[@"restart"]=@([S(request[@"action"])isEqualToString:@"restart"]);payload[@"action"]=@"startForeground";payload[@"callerUID"]=@(getuid());
        NSString *path=[s.directory stringByAppendingPathComponent:@"request.json"];if(!SaveJSON(payload,path))Fail(@"Cannot create the folder-access server request.");
        @synchronized([AFPFolderSession class]){folderSession=s;}
        [NSThread detachNewThreadWithBlock:^{@autoreleasepool{
            NSDictionary *completion=nil;
            @try{
                NSString *cmd=[NSString stringWithFormat:@"%@ --admin %@",Quote(HelperPath()),Quote(path)];
                NSString *escaped=[[cmd stringByReplacingOccurrencesOfString:@"\\"withString:@"\\\\"]stringByReplacingOccurrencesOfString:@"\""withString:@"\\\""];
                // Keep the GUI/authorization/native helper chain alive.
                NSString *script=[NSString stringWithFormat:@"with timeout of 31536000 seconds\ndo shell script \"%@\" with administrator privileges\nend timeout\n",escaped];
                NSString *replyPath=[s.directory stringByAppendingPathComponent:@"authorization.log"];
                if(![fm createFileAtPath:replyPath contents:[NSData data]attributes:@{NSFilePosixPermissions:@0600}])Fail(@"Cannot create private authorization output.");
                NSFileHandle *reply=[NSFileHandle fileHandleForWritingAtPath:replyPath];
                NSTask *launcher=[NSTask new];launcher.executableURL=[NSURL fileURLWithPath:@"/usr/bin/osascript"];launcher.arguments=@[];
                NSPipe *input=[NSPipe pipe];launcher.standardInput=input;launcher.standardOutput=reply;launcher.standardError=reply;
                NSError *launchError=nil;if(![launcher launchAndReturnError:&launchError])Fail(S(launchError.localizedDescription));
                [[input fileHandleForWriting]writeData:[script dataUsingEncoding:NSUTF8StringEncoding]];[[input fileHandleForWriting]closeFile];
                [launcher waitUntilExit];[reply closeFile];NSString *text=ReadText(replyPath);
                if(launcher.terminationStatus!=0)Fail(text.length?text:@"Administrator authorization was cancelled or failed.");
                completion=[NSJSONSerialization JSONObjectWithData:[text dataUsingEncoding:NSUTF8StringEncoding]options:0 error:NULL];
                if(![completion isKindOfClass:[NSDictionary class]])Fail(@"The server helper returned an unreadable result.");
            }@catch(NSException *e){completion=@{@"ok":@NO,@"message":S(e.reason),@"output":@""};}
            @synchronized(s){if(s.stopFD>=0){close(s.stopFD);s.stopFD=-1;}}
            // Preserve bounded diagnostics in the app's private activity log,
            // then remove consumed grants, authorization output and IPC files.
            @try {
                NSString *tail=@"";int logFD=open([[s.directory stringByAppendingPathComponent:@"server.log"]fileSystemRepresentation],O_RDONLY|O_NOFOLLOW|O_CLOEXEC);struct stat a;
                if(logFD>=0){if(!fstat(logFD,&a)&&S_ISREG(a.st_mode)&&a.st_uid==getuid()&&a.st_size>0){off_t start=a.st_size>32768?a.st_size-32768:0;char buffer[32768];ssize_t n=pread(logFD,buffer,sizeof buffer,start);if(n>0)tail=[[NSString alloc]initWithBytes:buffer length:(NSUInteger)n encoding:NSUTF8StringEncoding]?:@"[Server log tail could not be decoded.]";}close(logFD);}
                Log([NSString stringWithFormat:@"App-managed server: %@\n%@\n%@",S(completion[@"message"]),S(completion[@"output"]),tail]);
            } @catch(NSException *ignored) {}
            [fm removeItemAtPath:s.directory error:NULL];s.completion=completion;s.finished=YES;
        }}];
        NSDate *until=[NSDate dateWithTimeIntervalSinceNow:1800];
        while(until.timeIntervalSinceNow>0){
            NSDictionary *status=JSONFile([s.directory stringByAppendingPathComponent:@"status.json"]);
            if([S(status[@"phase"])isEqualToString:@"running"]&&!s.finished)return status;
            if(s.finished){NSDictionary *result=s.completion?:@{@"ok":@NO,@"message":@"Server authorization ended.",@"output":@""};[fm removeItemAtPath:s.directory error:NULL];return result;}
            [NSThread sleepForTimeInterval:0.1];
        }
        AFPStopForegroundServer();Fail(@"Server authorization timed out; a stop request remains pending.");
    }@catch(NSException *e){if(!AFPForegroundServerActive()){@synchronized(s){if(s.stopFD>=0){close(s.stopFD);s.stopFD=-1;}}[fm removeItemAtPath:s.directory error:NULL];}@throw;}
}

NSDictionary *AFPStartForegroundServer(NSDictionary *request){
    if(geteuid()==0)Fail(@"Start the folder-access server from the normal app account.");
    int lock=-1;
    @try {
        NSString *path=[SupportDir()stringByAppendingPathComponent:@"metadata.lock"];struct stat a;
        lock=open(path.fileSystemRepresentation,O_CREAT|O_RDWR|O_NOFOLLOW|O_CLOEXEC,0600);
        if(lock<0||fstat(lock,&a)||!S_ISREG(a.st_mode)||a.st_uid!=getuid()||(a.st_mode&077)||a.st_nlink!=1||flock(lock,LOCK_EX|LOCK_NB))
            Fail(@"Metadata maintenance is currently running or its lock is unsafe. Retry the server change when it finishes.");
        return StartForegroundSession(request);
    } @finally {if(lock>=0){flock(lock,LOCK_UN);close(lock);}}
}

static int Channel(int directory,const char *name,int flags,uid_t owner,BOOL fifo){
    int fd=openat(directory,name,flags|O_NOFOLLOW|O_NONBLOCK|O_CLOEXEC);struct stat a;
    if(fd<0||fstat(fd,&a)||a.st_uid!=owner||(a.st_mode&077)||a.st_nlink!=1||(fifo?!S_ISFIFO(a.st_mode):!S_ISREG(a.st_mode))){if(fd>=0)close(fd);Fail(@"The private server channel is unsafe.");}return fd;
}
static void SessionStatus(int fd,NSDictionary *status){
    NSData *data=[JSON(status)dataUsingEncoding:NSUTF8StringEncoding];
    if(ftruncate(fd,0)||pwrite(fd,data.bytes,data.length,0)!=(ssize_t)data.length||fsync(fd))Fail(@"Cannot publish the private server status.");
}
static volatile sig_atomic_t sessionInterrupted;
static void SessionSignal(int sig){(void)sig;sessionInterrupted=1;}
// Internal regression entry point. The descriptor must be a nonblocking FIFO;
// no server, privileges or GUI are needed to exercise its lifetime semantics.
BOOL AFPReadFolderStopChannel(int fd,BOOL *cancelled){
    if(!cancelled)Fail(@"Missing server stop-channel state.");
    if(*cancelled)return YES;
    // A nonblocking read distinguishes a live writer with no request (EAGAIN)
    // from a GUI that died before this helper opened its FIFO (EOF).
    char bytes[64];ssize_t n;do{n=read(fd,bytes,sizeof bytes);}while(n<0&&errno==EINTR);
    if(n>=0){*cancelled=YES;return YES;}
    if(errno==EAGAIN||errno==EWOULDBLOCK)return NO;
    Fail(@"Cannot inspect the server stop channel.");
}
static BOOL SessionCancelled(int fd){
    BOOL cancelled=sessionInterrupted!=0;
    BOOL result=AFPReadFolderStopChannel(fd,&cancelled);if(cancelled)sessionInterrupted=1;return result;
}
static int ControlLock(void){
    int fd=open("/var/run/afpserver-control.lock",O_CREAT|O_RDWR|O_NOFOLLOW|O_CLOEXEC,0600);struct stat a;
    if(fd<0||fstat(fd,&a)||!S_ISREG(a.st_mode)||a.st_uid!=0||(a.st_mode&077)||a.st_nlink!=1||flock(fd,LOCK_EX|LOCK_NB)){if(fd>=0)close(fd);Fail(@"Another administrator operation is running or the server lock is unsafe.");}return fd;
}
static BOOL ListenerReady(NSString *port,pid_t master){
    NSDictionary *children=Run(@"/usr/bin/pgrep",@[@"-P",[NSString stringWithFormat:@"%d",master],@"-x",@"afpd"],4,nil);
    if([children[@"code"]integerValue]>1)Fail(@"Cannot identify this Netatalk server's AFP daemon.");
    NSMutableArray *pids=[NSMutableArray array];for(NSString *line in Lines(children[@"out"]))if([Trim(line)length]){if(!Match(@"^[0-9]+$",Trim(line)))Fail(@"The AFP daemon identity is invalid.");[pids addObject:Trim(line)];}
    if(!pids.count)return NO;
    NSDictionary *r=Run(@"/usr/sbin/lsof",@[@"-nP",@"-a",@"-p",[pids componentsJoinedByString:@","],@"-c",@"afpd",@"-iTCP",@"-FpcufnT"],4,nil);
    if([r[@"code"]integerValue]>1)Fail(@"Cannot inspect the AFP listening socket.");
    for(NSDictionary *row in SocketRows(r[@"out"]))if([row[@"state"]isEqualToString:@"LISTEN"]&&[S(row[@"local"])hasSuffix:[@":"stringByAppendingString:port]])return YES;
    return NO;
}
NSDictionary *AFPServeForeground(NSDictionary *r,int directory){
    int control=-1,status=-1,stop=-1,output=-1;NSArray *scopes=nil;NSTask *task=nil;BOOL started=NO;
    struct sigaction previousTERM,previousHUP,previousINT,handler={0};BOOL signalsInstalled=NO;
    NSMutableString *detail=[NSMutableString string];
    @try{
        if(geteuid()!=0)Fail(@"The folder-access server needs normal administrator authorization.");
        sessionInterrupted=0;handler.sa_handler=SessionSignal;sigemptyset(&handler.sa_mask);
        if(sigaction(SIGTERM,&handler,&previousTERM))Fail(@"Cannot prepare the server shutdown handler.");
        if(sigaction(SIGHUP,&handler,&previousHUP)){sigaction(SIGTERM,&previousTERM,NULL);Fail(@"Cannot prepare the server shutdown handler.");}
        if(sigaction(SIGINT,&handler,&previousINT)){sigaction(SIGTERM,&previousTERM,NULL);sigaction(SIGHUP,&previousHUP,NULL);Fail(@"Cannot prepare the server shutdown handler.");}signalsInstalled=YES;
        uid_t user=[r[@"callerUID"]unsignedIntValue];if(user<500)Fail(@"A normal logged-in account is required for folder access.");
        status=Channel(directory,"status.json",O_RDWR,user,NO);stop=Channel(directory,"stop.fifo",O_RDONLY,user,YES);output=Channel(directory,"server.log",O_WRONLY,user,NO);
        control=ControlLock();NSString *config=Canonical(r[@"config"]);NSDictionary *install=Installation(config);
        if(!config.length||![config isEqualToString:Canonical(install[@"serviceConfig"])])Fail(@"Select the installed Netatalk service's configuration before starting the folder-access server.");
        NSString *binary=Tool(@"netatalk");if(!binary.length)Fail(@"The installed Netatalk service controller was not found.");
        if([install[@"boot"]boolValue])Fail(@"Disable Netatalk system-boot startup before using app-held folder access. These shares require this app after login.");
        NSString *configText=ReadText(config);AFPConfig *cfg=[[AFPConfig alloc]initWithText:configText];[cfg validate];NSArray *shares=cfg.shares;
        scopes=AFPResolveFolderGrants(r[@"folderAccess"],shares);if(!scopes.count)Fail(@"Grant access to the protected share in Shares before starting it.");
        RequireProtectedGrantCoverage(scopes,shares,user);
        NSDictionary *probe=Run(HelperPath(),@[@"--folder-probe",[NSString stringWithFormat:@"%u",user]],30,[JSON(@{@"shares":shares,@"folderAccess":r[@"folderAccess"]})dataUsingEncoding:NSUTF8StringEncoding]);
        NSDictionary *checks=[NSJSONSerialization JSONObjectWithData:[S(probe[@"out"])dataUsingEncoding:NSUTF8StringEncoding]options:0 error:NULL];
        if(![probe[@"ok"]boolValue]||![checks[@"ok"]boolValue])Fail([NSString stringWithFormat:@"The authorized helper cannot access the protected share as your account. No server switch was made.\n%@",[S(checks[@"error"])length]?S(checks[@"error"]):S(probe[@"out"])]);
        if(SessionCancelled(stop))Fail(@"The server start was cancelled.");
        if(![ReadText(config)isEqualToString:configText])Fail(@"afp.conf changed during the folder check. Refresh and retry. No server switch was made.");
        BOOL running=Running(@"netatalk")||Running(@"afpd");
        if(running){
            if(![r[@"restart"]boolValue])Fail(@"The existing server is running. Use Restart after saving files and disconnecting clients to switch to app-held folder access.");
            if(![Canonical(install[@"activeConfig"])isEqualToString:config])Fail(@"The running server uses another configuration. It was not stopped.");
            NSDictionary *stopped=AdminExecute(@{@"action":@"stop",@"config":config});if(![stopped[@"ok"]boolValue])Fail(S(stopped[@"message"]));[detail appendString:S(stopped[@"output"])];
        }
        if(SessionCancelled(stop))Fail(@"The server start was cancelled. The server is stopped.");
        if(![ReadText(config)isEqualToString:configText])Fail(@"afp.conf changed during the server switch. The server is stopped; refresh before starting again.");
        task=[NSTask new];task.executableURL=[NSURL fileURLWithPath:binary];task.arguments=@[@"-d",@"-F",config];
        task.environment=@{@"PATH":@"/opt/homebrew/bin:/opt/homebrew/sbin:/usr/local/bin:/usr/local/sbin:/usr/bin:/usr/sbin:/bin:/sbin",@"LC_ALL":@"C"};
        NSFileHandle *log=[[NSFileHandle alloc]initWithFileDescriptor:output closeOnDealloc:NO];task.standardInput=[NSFileHandle fileHandleForReadingAtPath:@"/dev/null"];task.standardOutput=log;task.standardError=log;
        NSError *error=nil;if(![task launchAndReturnError:&error])Fail(S(error.localizedDescription));started=YES;
        NSString *port=S(cfg.global[@"afp port"]);if(!port.length)port=@"548";
        BOOL ready=NO;NSDate *until=[NSDate dateWithTimeIntervalSinceNow:20];
        while(task.running&&until.timeIntervalSinceNow>0&&!SessionCancelled(stop)){if(ListenerReady(port,task.processIdentifier)){ready=YES;break;}[NSThread sleepForTimeInterval:0.2];}
        if(!ready)Fail(@"The app-managed server did not open the configured AFP listener. It will be stopped; inspect Activity & Diagnostics.");
        [detail appendString:@"\nFolder and extended-attribute checks passed as the logged-in account. AFP listener verified. Reconnect the Classic Mac to verify its volume list. Keep AFP Server running; closing its window is allowed."];
        SessionStatus(status,@{@"ok":@YES,@"phase":@"running",@"message":@"App-managed AFP server started.",@"output":detail,@"foregroundServer":@YES,@"folderChecks":checks[@"checks"]?:@[],@"pid":@(task.processIdentifier)});
        flock(control,LOCK_UN);close(control);control=-1;
        while(task.running&&!SessionCancelled(stop))[NSThread sleepForTimeInterval:0.2];
        BOOL requested=SessionCancelled(stop);if(!requested)Fail(@"The app-managed Netatalk process exited unexpectedly. Review Activity & Diagnostics.");
        if(task.running)[task terminate];until=[NSDate dateWithTimeIntervalSinceNow:20];while(task.running&&until.timeIntervalSinceNow>0)[NSThread sleepForTimeInterval:0.2];
        if(task.running)Fail(@"Netatalk did not confirm termination. The helper keeps its grants until the process exits.");
        [task waitUntilExit];
        if(Running(@"afpd")||Running(@"netatalk")||Running(@"cnid_metad")||Running(@"cnid_dbd"))Fail(@"A Netatalk process remains after the app-managed server stopped. Review its state before quitting.");
        return @{@"ok":@YES,@"message":@"App-managed server stopped.",@"output":detail};
    }@catch(NSException *e){
        NSDictionary *failure=@{@"ok":@NO,@"phase":@"error",@"message":S(e.reason),@"output":detail};
        if(status>=0)@try{SessionStatus(status,failure);}@catch(NSException *ignored){}
        if(started&&task.running){[task terminate];while(task.running)[NSThread sleepForTimeInterval:0.2];[task waitUntilExit];}
        return failure;
    }@finally{for(NSURL *url in scopes)[url stopAccessingSecurityScopedResource];if(control>=0){flock(control,LOCK_UN);close(control);}if(stop>=0)close(stop);if(status>=0)close(status);if(output>=0)close(output);if(signalsInstalled){sigaction(SIGTERM,&previousTERM,NULL);sigaction(SIGHUP,&previousHUP,NULL);sigaction(SIGINT,&previousINT,NULL);}}
}
