#import <XCTest/XCTest.h>
#import "../Source/Core.h"
#include <sys/xattr.h>
extern BOOL AFPReadFolderStopChannel(int fd,BOOL *cancelled);

@interface FolderAccessTests : XCTestCase
@property(nonatomic,copy) NSString *base;
@property(nonatomic,copy) NSString *folder;
@property(nonatomic,copy) NSString *existingFile;
@end

@implementation FolderAccessTests
- (void)setUp {
    [super setUp];
    self.base=[[NSTemporaryDirectory() stringByAppendingPathComponent:[@"afp-folder-fixture-" stringByAppendingString:NSUUID.UUID.UUIDString]] stringByResolvingSymlinksInPath];
    self.folder=[self.base stringByAppendingPathComponent:@"share"];
    NSError *error=nil;
    XCTAssertTrue([[NSFileManager defaultManager] createDirectoryAtPath:self.folder withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions:@0700} error:&error],@"%@",error);
    self.existingFile=[self.folder stringByAppendingPathComponent:@"existing-data"];
    XCTAssertTrue([[@"keep the original bytes\n" dataUsingEncoding:NSUTF8StringEncoding] writeToFile:self.existingFile options:NSDataWritingAtomic error:&error],@"%@",error);
    const char marker[]="existing metadata";
    XCTAssertEqual(setxattr(self.existingFile.fileSystemRepresentation,"org.local.afpserver.fixture",marker,sizeof marker,0,XATTR_CREATE),0);
}
- (void)tearDown {
    if(self.base) [[NSFileManager defaultManager] removeItemAtPath:self.base error:NULL];
    [super tearDown];
}
- (NSData *)existingAttribute {
    ssize_t length=getxattr(self.existingFile.fileSystemRepresentation,"org.local.afpserver.fixture",NULL,0,0,XATTR_NOFOLLOW);
    if(length<0) return nil;
    NSMutableData *data=[NSMutableData dataWithLength:(NSUInteger)length];
    if(getxattr(self.existingFile.fileSystemRepresentation,"org.local.afpserver.fixture",data.mutableBytes,data.length,0,XATTR_NOFOLLOW)!=length) return nil;
    return data;
}
- (void)assertProbePreservesExistingDataAndLeavesNoTemporaryFile:(BOOL)writeTest {
    NSData *before=[NSData dataWithContentsOfFile:self.existingFile];
    NSData *beforeEA=[self existingAttribute];
    NSArray *beforeEntries=[[[NSFileManager defaultManager] contentsOfDirectoryAtPath:self.folder error:NULL] sortedArrayUsingSelector:@selector(compare:)];
    NSDictionary *report=AFPProbeFolder(self.folder,writeTest);
    XCTAssertTrue([report[@"ok"] boolValue],@"%@",report);
    XCTAssertTrue([report[@"directoryRead"] boolValue]);
    XCTAssertTrue([report[@"extendedAttributesRead"] boolValue]);
    XCTAssertEqual([report[@"temporaryWriteAndEA"] boolValue],writeTest);
    XCTAssertEqual([report[@"uid"] unsignedIntValue],(unsigned int)geteuid());
    XCTAssertEqualObjects([NSData dataWithContentsOfFile:self.existingFile],before);
    XCTAssertEqualObjects([self existingAttribute],beforeEA);
    NSArray *afterEntries=[[[NSFileManager defaultManager] contentsOfDirectoryAtPath:self.folder error:NULL] sortedArrayUsingSelector:@selector(compare:)];
    XCTAssertEqualObjects(afterEntries,beforeEntries,@"A folder probe must remove its own temporary file.");
}
- (void)testReadProbeChecksAnActualDirectoryWithoutChangingExistingFiles {
    [self assertProbePreservesExistingDataAndLeavesNoTemporaryFile:NO];
}
- (void)testWriteProbeCleansUpAndPreservesExistingFileBytesAndAttributes {
    [self assertProbePreservesExistingDataAndLeavesNoTemporaryFile:YES];
}
- (void)testProbeRejectsASymlinkRootWithoutModifyingItsTarget {
    NSString *alias=[self.base stringByAppendingPathComponent:@"linked-share"];
    NSError *error=nil;
    XCTAssertTrue([[NSFileManager defaultManager] createSymbolicLinkAtPath:alias withDestinationPath:self.folder error:&error],@"%@",error);
    NSData *before=[NSData dataWithContentsOfFile:self.existingFile];
    XCTAssertThrows(AFPProbeFolder(alias,YES));
    XCTAssertEqualObjects([NSData dataWithContentsOfFile:self.existingFile],before);
    XCTAssertEqualObjects([[NSFileManager defaultManager] contentsOfDirectoryAtPath:self.folder error:NULL],(@[@"existing-data"]));
}
- (void)testProbeRejectsARegularFile {
    NSData *before=[NSData dataWithContentsOfFile:self.existingFile];
    XCTAssertThrows(AFPProbeFolder(self.existingFile,YES));
    XCTAssertEqualObjects([NSData dataWithContentsOfFile:self.existingFile],before);
}
- (void)testProbeReportsAMissingDirectoryAsUnavailable {
    XCTAssertThrows(AFPProbeFolder([self.base stringByAppendingPathComponent:@"missing"],NO));
}
- (NSArray *)sharesForPath:(NSString *)path {
    return @[@{@"path":path,@"options":@{@"read only":@"no"}}];
}
- (NSDictionary *)grantForFolder:(NSString *)folder {
    NSError *error=nil;
    // This deliberately creates an implicit bookmark, without the explicit
    // security-scope flag. Its transfer is what the native helper consumes.
    NSData *data=[[NSURL fileURLWithPath:folder isDirectory:YES] bookmarkDataWithOptions:0 includingResourceValuesForKeys:nil relativeToURL:nil error:&error];
    XCTAssertNotNil(data,@"%@",error);
    if(!data) return @{};
    return @{@"path":folder,@"bookmark":[data base64EncodedStringWithOptions:0]};
}
- (NSString *)createOtherFolder {
    NSString *other=[self.base stringByAppendingPathComponent:@"other-share"];
    NSError *error=nil;
    XCTAssertTrue([[NSFileManager defaultManager] createDirectoryAtPath:other withIntermediateDirectories:NO attributes:@{NSFilePosixPermissions:@0700} error:&error],@"%@",error);
    return other;
}
- (void)testImplicitBookmarkRoundTripResolvesOnlyTheConfiguredFolder {
    NSArray *urls=nil;
    @try {
        urls=AFPResolveFolderGrants(@[[self grantForFolder:self.folder]],[self sharesForPath:self.folder]);
        XCTAssertEqual(urls.count,(NSUInteger)1);
        NSURL *resolved=urls.firstObject;
        XCTAssertTrue(resolved.isFileURL);
        XCTAssertEqualObjects(resolved.path.stringByResolvingSymlinksInPath,self.folder);
        NSDictionary *report=AFPProbeFolder(resolved.path,NO);
        XCTAssertTrue([report[@"ok"] boolValue]);
    } @finally {
        for(NSURL *url in urls) [url stopAccessingSecurityScopedResource];
    }
}
- (void)testDamagedBookmarkTokensAreRejected {
    NSArray *shares=[self sharesForPath:self.folder];
    XCTAssertThrows(AFPResolveFolderGrants(@[@{@"path":self.folder,@"bookmark":@"not-base64!"}],shares));
    NSString *invalidBookmark=[[@"not a bookmark" dataUsingEncoding:NSUTF8StringEncoding] base64EncodedStringWithOptions:0];
    XCTAssertThrows(AFPResolveFolderGrants(@[@{@"path":self.folder,@"bookmark":invalidBookmark}],shares));
}
- (void)testGrantForAnUnconfiguredFolderCannotAddAShare {
    NSString *other=[self createOtherFolder];
    NSDictionary *grant=[self grantForFolder:self.folder];
    XCTAssertThrows(AFPResolveFolderGrants(@[grant],[self sharesForPath:other]));
}
- (void)testBookmarkCannotBeRelabelledAsAnotherConfiguredFolder {
    NSString *other=[self createOtherFolder];
    NSMutableDictionary *grant=[[self grantForFolder:self.folder] mutableCopy];
    grant[@"path"]=other;
    XCTAssertThrows(AFPResolveFolderGrants(@[grant],[self sharesForPath:other]));
}
- (void)testDuplicateGrantsForOneFolderAreRejected {
    NSDictionary *grant=[self grantForFolder:self.folder];
    XCTAssertThrows(AFPResolveFolderGrants(@[grant,grant],[self sharesForPath:self.folder]));
}
- (void)testMovedFolderDoesNotSilentlyRewriteTheConfiguredShare {
    NSDictionary *grant=[self grantForFolder:self.folder];
    NSString *moved=[self.base stringByAppendingPathComponent:@"moved-share"];
    NSError *error=nil;
    XCTAssertTrue([[NSFileManager defaultManager] moveItemAtPath:self.folder toPath:moved error:&error],@"%@",error);
    XCTAssertThrows(AFPResolveFolderGrants(@[grant],[self sharesForPath:self.folder]));
}
- (void)testReplacingTheConfiguredPathDoesNotReuseTheOldGrant {
    NSDictionary *grant=[self grantForFolder:self.folder];
    NSString *moved=[self.base stringByAppendingPathComponent:@"original-share-moved"];
    NSError *error=nil;
    XCTAssertTrue([[NSFileManager defaultManager] moveItemAtPath:self.folder toPath:moved error:&error],@"%@",error);
    XCTAssertTrue([[NSFileManager defaultManager] createDirectoryAtPath:self.folder withIntermediateDirectories:NO attributes:@{NSFilePosixPermissions:@0700} error:&error],@"%@",error);
    XCTAssertThrows(AFPResolveFolderGrants(@[grant],[self sharesForPath:self.folder]));
    XCTAssertEqual([[NSFileManager defaultManager] contentsOfDirectoryAtPath:self.folder error:NULL].count,(NSUInteger)0);
}
- (void)testMalformedGrantRecordsFailInsteadOfAssumingAccess {
    NSArray *shares=[self sharesForPath:self.folder];
    XCTAssertThrows(AFPResolveFolderGrants((id)@{},shares));
    XCTAssertThrows(AFPResolveFolderGrants((id)@[@"not a record"],shares));
    XCTAssertThrows(AFPResolveFolderGrants(@[@{@"path":self.folder}],shares));
}
- (NSString *)createStopFIFO {
    NSString *path=[self.base stringByAppendingPathComponent:@"stop.fifo"];
    XCTAssertEqual(mkfifo(path.fileSystemRepresentation,0600),0);
    return path;
}
- (void)testStopChannelCancelsWhenReaderOpensAfterWriterAlreadyClosed {
    NSString *path=[self createStopFIFO];int reader=-1,writer=-1;
    @try {
        writer=open(path.fileSystemRepresentation,O_RDWR|O_NONBLOCK|O_CLOEXEC);XCTAssertGreaterThanOrEqual(writer,0);
        close(writer);writer=-1;
        reader=open(path.fileSystemRepresentation,O_RDONLY|O_NONBLOCK|O_CLOEXEC);XCTAssertGreaterThanOrEqual(reader,0);
        BOOL cancelled=NO;
        XCTAssertTrue(AFPReadFolderStopChannel(reader,&cancelled));XCTAssertTrue(cancelled);
    } @finally {if(reader>=0)close(reader);if(writer>=0)close(writer);}
}
- (void)testStopChannelKeepsRunningWhileItsWriterIsAliveAndIdle {
    NSString *path=[self createStopFIFO];int reader=-1,writer=-1;
    @try {
        writer=open(path.fileSystemRepresentation,O_RDWR|O_NONBLOCK|O_CLOEXEC);XCTAssertGreaterThanOrEqual(writer,0);
        reader=open(path.fileSystemRepresentation,O_RDONLY|O_NONBLOCK|O_CLOEXEC);XCTAssertGreaterThanOrEqual(reader,0);
        BOOL cancelled=NO;
        XCTAssertFalse(AFPReadFolderStopChannel(reader,&cancelled));XCTAssertFalse(cancelled);
        XCTAssertFalse(AFPReadFolderStopChannel(reader,&cancelled));XCTAssertFalse(cancelled);
    } @finally {if(reader>=0)close(reader);if(writer>=0)close(writer);}
}
- (void)testStopRequestRemainsCancelledAfterItsBytesHaveBeenConsumed {
    NSString *path=[self createStopFIFO];int reader=-1,writer=-1;
    @try {
        writer=open(path.fileSystemRepresentation,O_RDWR|O_NONBLOCK|O_CLOEXEC);XCTAssertGreaterThanOrEqual(writer,0);
        reader=open(path.fileSystemRepresentation,O_RDONLY|O_NONBLOCK|O_CLOEXEC);XCTAssertGreaterThanOrEqual(reader,0);
        const char request[]="stop\n";XCTAssertEqual(write(writer,request,sizeof request-1),(ssize_t)sizeof request-1);
        BOOL cancelled=NO;
        XCTAssertTrue(AFPReadFolderStopChannel(reader,&cancelled));XCTAssertTrue(cancelled);
        XCTAssertTrue(AFPReadFolderStopChannel(reader,&cancelled));XCTAssertTrue(cancelled);
    } @finally {if(reader>=0)close(reader);if(writer>=0)close(writer);}
}
- (void)testStopChannelCancelsAfterAnInitiallyLiveWriterCloses {
    NSString *path=[self createStopFIFO];int reader=-1,writer=-1;
    @try {
        writer=open(path.fileSystemRepresentation,O_RDWR|O_NONBLOCK|O_CLOEXEC);XCTAssertGreaterThanOrEqual(writer,0);
        reader=open(path.fileSystemRepresentation,O_RDONLY|O_NONBLOCK|O_CLOEXEC);XCTAssertGreaterThanOrEqual(reader,0);
        BOOL cancelled=NO;XCTAssertFalse(AFPReadFolderStopChannel(reader,&cancelled));
        close(writer);writer=-1;
        XCTAssertTrue(AFPReadFolderStopChannel(reader,&cancelled));XCTAssertTrue(cancelled);
    } @finally {if(reader>=0)close(reader);if(writer>=0)close(writer);}
}
@end
