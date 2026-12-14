#import "Core.h"
#import "Interface.h"
#import "ConnectionGuide.h"
#import <ScreenCaptureKit/ScreenCaptureKit.h>

static void SaveTestWindow(NSWindow *window, NSString *path) {
    if (@available(macOS 14.4, *)) {
        CGWindowID number = (CGWindowID)window.windowNumber;
        CGFloat scale = window.backingScaleFactor;
        __block BOOL done = NO;
        [SCShareableContent
            getCurrentProcessShareableContentWithCompletionHandler:^(SCShareableContent *content, NSError *error) {
                SCWindow *own = nil;
                for (SCWindow *item in content.windows)
                    if (item.windowID == number) {
                        own = item;
                        break;
                    }
                if (!own) {
                    NSLog(@"No test window available %@", error.localizedDescription);
                    dispatch_async(dispatch_get_main_queue(), ^{
                        done = YES;
                    });
                    return;
                }
                SCContentFilter *filter = [[SCContentFilter alloc] initWithDesktopIndependentWindow:own];
                SCStreamConfiguration *configuration = [SCStreamConfiguration new];
                configuration.width = round(own.frame.size.width * scale);
                configuration.height = round(own.frame.size.height * scale);
                configuration.showsCursor = NO;
                configuration.ignoreShadowsSingleWindow = YES;
                [SCScreenshotManager
                    captureImageWithFilter:filter
                             configuration:configuration
                         completionHandler:^(CGImageRef image, NSError *error) {
                             if (image) {
                                 NSBitmapImageRep *rep = [[NSBitmapImageRep alloc] initWithCGImage:image];
                                 NSData *png = [rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
                                 [png writeToFile:path atomically:YES];
                             } else
                                 NSLog(@"No test window bitmap %@", error.localizedDescription);
                             dispatch_async(dispatch_get_main_queue(), ^{
                                 done = YES;
                             });
                         }];
            }];
        NSDate *end = [NSDate dateWithTimeIntervalSinceNow:2];
        while (!done && [end timeIntervalSinceNow] > 0)
            [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.03]];
    }
}

#include <dirent.h>
@interface AFPFlippedView : NSView
@end
@implementation AFPFlippedView

- (instancetype)initWithFrame:(NSRect)frame {
    if ((self = [super initWithFrame:frame]))
        [self setClipsToBounds:YES];
    return self;
}

- (BOOL)isFlipped {
    return YES;
}

@end

static NSTextField *Label(NSView *v, NSString *text, NSRect frame, CGFloat size, BOOL bold) {
    NSTextField *x = [NSTextField labelWithString:text ?: @""];
    [x setFrame:frame];
    [x setFont:bold ? [NSFont boldSystemFontOfSize:size] : [NSFont systemFontOfSize:size]];
    [x setSelectable:YES];
    [x setAutoresizingMask:NSViewWidthSizable | NSViewMaxYMargin];
    [v addSubview:x];
    return x;
}

static NSTextField *Note(NSView *v, NSString *text, NSRect frame) {
    NSTextField *x = [NSTextField wrappingLabelWithString:text];
    [x setFrame:frame];
    [x setFont:[NSFont systemFontOfSize:12]];
    [x setTextColor:[NSColor secondaryLabelColor]];
    [x setAutoresizingMask:NSViewWidthSizable | NSViewMaxYMargin];
    [v addSubview:x];
    return x;
}

static NSButton *Button(NSView *v, NSString *title, NSRect r, id target, SEL action) {
    NSButton *b = [NSButton buttonWithTitle:title target:target action:action];
    [b setFrame:r];
    [b setBezelStyle:NSBezelStyleRounded];
    [b setAutoresizingMask:NSViewMaxYMargin];
    [v addSubview:b];
    return b;
}

static NSButton *Check(NSView *v, NSString *title, NSRect r, BOOL on, id target, SEL action) {
    NSButton *b = [NSButton checkboxWithTitle:title target:target action:action];
    [b setFrame:r];
    [b setState:on ? NSControlStateValueOn : NSControlStateValueOff];
    [b setAutoresizingMask:NSViewWidthSizable | NSViewMaxYMargin];
    [v addSubview:b];
    return b;
}

static NSTextField *Field(NSView *v, NSString *text, NSRect r, BOOL secure) {
    NSTextField *x = secure ? [[NSSecureTextField alloc] initWithFrame:r] : [[NSTextField alloc] initWithFrame:r];
    [x setStringValue:S(text)];
    [x setFont:[NSFont systemFontOfSize:13]];
    [x setAutoresizingMask:NSViewWidthSizable | NSViewMaxYMargin];
    [v addSubview:x];
    return x;
}

static NSTextView *TextBox(NSView *v, NSRect r, NSString *text) {
    NSScrollView *sc = [[NSScrollView alloc] initWithFrame:r];
    [sc setHasVerticalScroller:YES];
    [sc setAutohidesScrollers:YES];
    [sc setBorderType:1];
    [sc setAutoresizingMask:NSViewWidthSizable | NSViewHeightSizable];
    NSTextView *tv = [[NSTextView alloc] initWithFrame:NSMakeRect(0, 0, r.size.width, r.size.height)];
    [tv setEditable:NO];
    [tv setSelectable:YES];
    [tv setFont:[NSFont monospacedSystemFontOfSize:11 weight:0]];
    [tv setTextColor:[NSColor textColor]];
    [tv setBackgroundColor:[NSColor textBackgroundColor]];
    [tv setTextContainerInset:NSMakeSize(10, 10)];
    [tv setMinSize:NSMakeSize(0, r.size.height)];
    [tv setMaxSize:NSMakeSize(100000, 100000)];
    [tv setVerticallyResizable:YES];
    [tv setHorizontallyResizable:NO];
    [tv setAutoresizingMask:NSViewWidthSizable];
    [tv setString:S(text)];
    [sc setDocumentView:tv];
    [v addSubview:sc];
    return tv;
}

static NSInteger Alert(NSString *title, NSString *body, NSArray *buttons) {
    NSAlert *a = [NSAlert new];
    [a setMessageText:title];
    [a setInformativeText:body ?: @""];
    [a setAlertStyle:NSAlertStyleInformational];
    for (NSString *s in buttons)
        [a addButtonWithTitle:s];
    return [a runModal];
}

static NSString *Choose(BOOL directory, NSString *prompt, NSString *initial) {
    NSOpenPanel *p = [NSOpenPanel openPanel];
    [p setCanChooseDirectories:directory];
    [p setCanChooseFiles:!directory];
    [p setAllowsMultipleSelection:NO];
    [p setCanCreateDirectories:directory];
    [p setMessage:prompt];
    if ([initial length])
        [p setDirectoryURL:[NSURL fileURLWithPath:initial]];
    return [p runModal] == NSModalResponseOK ? [[p URL] path] : nil;
}

static BOOL YesValue(id s) {
    return [@[ @"yes", @"true", @"on", @"1" ] containsObject:[S(s) lowercaseString]];
}

// These checks describe this app's access only. They cannot certify the AFP daemon.
static NSString *FolderAccessPath(NSString *path) {
    return [[S(path) stringByStandardizingPath] stringByResolvingSymlinksInPath];
}

static NSString *ProtectedFolderName(NSString *path) {
    NSArray *parts = [[S(path) stringByStandardizingPath] pathComponents];
    if ([parts count] > 3 && [parts[1] isEqualToString:@"Users"]) {
        if ([@[ @"Downloads", @"Desktop", @"Documents" ] containsObject:parts[3]])
            return parts[3];
        if ([parts count] > 4 && [parts[3] isEqualToString:@"Library"]) {
            if ([parts[4] isEqualToString:@"Mobile Documents"])
                return @"iCloud Drive";
            if ([parts[4] isEqualToString:@"CloudStorage"])
                return @"Cloud Storage";
        }
    }
    return @"";
}

static NSDictionary *ReadOnlyFolderAccess(NSString *path) {
    int fd = open([path fileSystemRepresentation], O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
    if (fd < 0) {
        int failure = errno;
        return @{
            @"ok" : @NO,
            @"error" : [NSString stringWithFormat:@"Cannot open the folder: %s", strerror(failure)],
            @"errno" : @(failure)
        };
    }
    int attributeError = 0, directoryError = 0;
    if (flistxattr(fd, NULL, 0, 0) < 0)
        attributeError = errno;
    DIR *directory = fdopendir(fd);
    if (!directory) {
        directoryError = errno;
        close(fd);
    } else {
        errno = 0;
        (void)readdir(directory);
        directoryError = errno;
        closedir(directory);
    }
    int failure = attributeError ?: directoryError;
    if (failure)
        return @{
            @"ok" : @NO,
            @"error" :
                [NSString stringWithFormat:@"Folder or extended-attribute access is blocked: %s", strerror(failure)],
            @"errno" : @(failure)
        };
    return @{
        @"ok" : @YES,
        @"checkedAt" : Stamp(),
        @"directoryRead" : @YES,
        @"attributeRead" : @YES,
        @"afpVerified" : @NO
    };
}

static NSInteger ServiceState(SMAppService *service) {
    @try {
        return [service status];
    } @catch (NSException *e) {
        AFPRecordException(e);
        return -1;
    }
}

static NSString *ServiceStatus(SMAppService *s) {
    switch (ServiceState(s)) {
    case 0:
        return @"Not registered";
    case 1:
        return @"Enabled";
    case 2:
        return @"Needs approval in System Settings";
    case 3:
        return @"Not found";
    default:
        return @"Unavailable (see diagnostics)";
    }
}

@interface AFPController : NSObject <NSApplicationDelegate, NSWindowDelegate, NSTableViewDataSource,
                                     NSTableViewDelegate, NSToolbarDelegate, NSMenuItemValidation>
@property (nonatomic, strong) NSWindow *window;
@property (nonatomic, strong) AFPConnectionGuide *guide;
@property (nonatomic, strong) NSSplitViewController *split;
@property (nonatomic, strong) NSSplitView *root;
@property (nonatomic, strong) NSScrollView *scroller;
@property (nonatomic, strong) AFPFlippedView *content;
@property (nonatomic, strong) NSStackView *body;
@property (nonatomic, strong) NSTableView *sidebar;
@property (nonatomic, strong) NSToolbarItem *powerItem, *refreshItem;
@property (nonatomic, strong) NSImageView *hostStateIcon;
@property (nonatomic, strong) NSTextField *hostTitle, *hostVersion, *hostState, *addressText, *addressHelp,
    *addressInterface, *listenerInfo, *sessionCount, *overviewWarnings, *connectionNote, *startupHint;
@property (nonatomic, strong) NSTextField *shareTitle, *sharePath, *shareSection, *targetLabel;
@property (nonatomic, strong) NSPopUpButton *addressPopup;
@property (nonatomic, strong) NSArray *addressesShown, *maintenanceButtons;
@property (nonatomic, copy) NSString *addressChoice;
@property (nonatomic, strong) NSButton *appLogin, *serverBoot, *autoMetadata, *statsToggle, *shellToggle,
    *addressButton, *hostUpdate;
@property (nonatomic, strong) NSTextField *lockHint;
@property (nonatomic, strong) NSButton *saveSettingsButton, *chooseConfigButton;
@property (nonatomic, strong) NSButton *addButton, *editButton, *removeButton, *revealButton, *targetButton,
    *grantButton, *passwordButton, *deleteButton, *aclButton, *disconnectButton, *adminButton;
@property (nonatomic, strong) NSStatusItem *statusItem;
@property (nonatomic, strong) AFPList *sharesTable, *sessionsTable, *socketsTable, *accountsTable;
@property (nonatomic, assign) BOOL updateIndicated;
@property (nonatomic, strong) NSTextView *activityText, *metadataText, *sessionRaw;
@property (nonatomic, strong) NSTextField *configField, *nameField, *portField, *statsGroup, *uamField, *dialogPath;
@property (nonatomic, strong) NSTimer *timer, *updateTimer;
@property (nonatomic, strong) NSDictionary *packageStatus;
@property (nonatomic, strong) NSTextField *updateInstalled, *updateLatest, *updateManager, *updateStatus,
    *updateChecked;
@property (nonatomic, strong) NSTextView *updateText;
@property (nonatomic, strong) NSButton *updateCheckButton, *updateInstallButton, *updateReleaseButton;
@property (nonatomic, strong) NSProgressIndicator *updateSpinner;
@property (nonatomic, assign) BOOL updateChecking, packageInstalling, packageSetupOnly;
@property (nonatomic, assign) NSTimeInterval updateLastAttempt;
@property (nonatomic, strong) NSDictionary *snapshot, *adminSnapshot;
@property (nonatomic, strong) NSMutableDictionary *folderAccessURLs, *folderAccessChecks, *folderHelperChecks;
@property (nonatomic, strong) NSTextField *folderAccessNote;
@property (nonatomic, strong) NSArray *users;
@property (nonatomic, strong) NSMutableDictionary *prefs;
@property (nonatomic, assign) NSInteger page;
@property (nonatomic, assign) BOOL busy, refreshing, editing, rebuildAfterRefresh, quittingForegroundServer,
    foregroundStartupVerified;
- (void)buildWindow;
- (void)drawPage;
- (void)refresh:(id)sender;
- (void)beginJob:(NSDictionary *)job;
- (void)restoreFolderAccess;
- (void)grantFolderAccess:(id)sender;
- (void)reviewFolderAccess:(id)sender;
- (NSString *)currentAddress;
- (NSString *)accessStatus:(NSDictionary *)entry;
- (NSDictionary *)selectedShare;
- (void)updateDisplay;
- (BOOL)prepareFolderAccessForServerAction;
- (void)saveFolderAccessURL:(NSURL *)url forPath:(NSString *)path;
- (BOOL)chooseFolderAccessForShare:(NSDictionary *)share showReport:(BOOL)report;
- (NSArray *)folderAccessTransferRecords;
- (BOOL)sharesNeedAppFolderAccess:(NSArray *)shares;
- (BOOL)allowConfigurationOperation:(NSString *)operation candidateShares:(NSArray *)shares;
@end
@implementation AFPController
#include "../Tests/InterfaceChecks.h"

- (void)applicationDidFinishLaunching:(NSNotification *)n {
    @try {
        AFPStartupLog(@"AppKit finished launching; creating the main window.");
        self.prefs = Prefs();
        self.packageStatus = JSONFile([SupportDir() stringByAppendingPathComponent:@"package-status.json"]) ?: @{};
        self.snapshot = [NSDictionary dictionary];
        self.users = [NSArray array];
        self.page = 0;
        self.folderAccessURLs = [NSMutableDictionary dictionary];
        self.folderAccessChecks = [NSMutableDictionary dictionary];
        self.folderHelperChecks = [NSMutableDictionary dictionary];
        if (!AFPSmokeReportPath)
            [self restoreFolderAccess];
        [self buildWindow];
        [self drawPage];
        if (AFPSmokeReportPath) {
            [self performSelector:@selector(finishSmokeTest:) withObject:nil afterDelay:0.2];
            return;
        }
        [self showWindow:nil];
        AFPStartupLog(@"Main window created. Monitoring starts on the next run-loop turn.");
        [self performSelector:@selector(beginMonitoring:) withObject:nil afterDelay:0.1];
    } @catch (NSException *e) {
        AFPRecordException(e);
        if (AFPSmokeReportPath) {
            SaveJSON(@{@"ok" : @NO, @"error" : [e reason] ?: @"Startup exception"}, AFPSmokeReportPath);
            [[NSApplication sharedApplication] terminate:nil];
        } else {
            Alert(@"AFP Server could not finish starting",
                  [NSString
                      stringWithFormat:@"%@\n\nThe startup log was saved. Use Activity & Diagnostics after reopening "
                                       @"the app, or inspect the startup log in ~/Library/Logs/AFPServer.",
                                       [e reason]],
                  @[ @"Close" ]);
            [[NSApplication sharedApplication] terminate:nil];
        }
    }
}

- (void)beginMonitoring:(id)sender {
    @try {
        [self refresh:nil];
        self.timer = [NSTimer scheduledTimerWithTimeInterval:5
                                                      target:self
                                                    selector:@selector(refresh:)
                                                    userInfo:nil
                                                     repeats:YES];
        self.updateTimer = [NSTimer scheduledTimerWithTimeInterval:900
                                                            target:self
                                                          selector:@selector(scheduledUpdateCheck:)
                                                          userInfo:nil
                                                           repeats:YES];
        [self performSelector:@selector(scheduledUpdateCheck:) withObject:nil afterDelay:2];
        NSString *legacy = [NSHomeDirectory()
            stringByAppendingPathComponent:@"Library/LaunchAgents/com.netatalk.classic-metadata.plist"];
        if ([[NSFileManager defaultManager] fileExistsAtPath:legacy])
            Alert(@"An older metadata agent is still installed",
                  @"The old scripts may still call dot_clean -m. Use Settings → Remove Legacy Agent before enabling "
                  @"the new worker. Nothing was changed automatically.",
                  @[ @"OK" ]);
    } @catch (NSException *e) {
        AFPRecordException(e);
        Alert(@"Monitoring could not start", [e reason], @[ @"OK" ]);
    }
}

- (void)finishSmokeTest:(id)sender {
    NSMutableArray *passed = [NSMutableArray array];
    @try {
        // Read-only discovery also exercises the real local Netatalk/config environment.
        self.snapshot = Snapshot(S(self.prefs[@"configPath"]));
        self.users = Accounts();
        NSString *renderDir = [AFPSmokeReportPath stringByAppendingString:@".pages"];
        NSError *renderError = nil;
        if (![[NSFileManager defaultManager] createDirectoryAtPath:renderDir
                                       withIntermediateDirectories:YES
                                                        attributes:@{NSFilePosixPermissions : @0700}
                                                             error:&renderError])
            Fail([@"Cannot create page-render directory: "
                stringByAppendingString:S([renderError localizedDescription])]);
        if (![S(self.prefs[@"selectedSection"]) length] && [self.snapshot[@"shares"] count])
            self.prefs[@"selectedSection"] = self.snapshot[@"shares"][0][@"section"];
        [self.window setIgnoresMouseEvents:YES];
        NSDictionary *env = NSProcessInfo.processInfo.environment;
        NSString *mode = env[@"AFP_TEST_APPEARANCE"];
        if (mode.length)
            self.window.appearance = [NSAppearance
                appearanceNamed:[mode isEqual:@"light"] ? NSAppearanceNameAqua : NSAppearanceNameDarkAqua];
        if ([env[@"AFP_TEST_COMPACT"] boolValue])
            [self.window setContentSize:NSMakeSize(814, 524)];
        [self showWindow:nil];
        for (NSInteger page = 0; page < 8; page++) {
            if (page == 0)
                [self drawPage];
            else
                [self.sidebar selectRowIndexes:[NSIndexSet indexSetWithIndex:[SidebarItems() indexOfObject:@(page)]]
                          byExtendingSelection:NO];
            if (self.page != page || ![self.window.title isEqual:PageTitles()[page]])
                Fail(@"Navigation did not select the expected page");
            if (page == 1 && self.sharesTable.records.count > 1)
                [self.sharesTable selectRowIndexes:[NSIndexSet indexSetWithIndex:1] byExtendingSelection:NO];
            [self updateDisplay];
            [self.root layoutSubtreeIfNeeded];
            [self validateSmokeControls:self.root];
            [self.window display];
            [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:(page == 0 ? 0.34 : 0.1)]];
            [self validateInterfaceLayout:self.root];
            if (NSHeight(self.content.bounds) > NSHeight(self.scroller.contentView.bounds) + 6) {
                [self.content scrollPoint:NSMakePoint(0, NSHeight(self.content.bounds))];
                [self.root layoutSubtreeIfNeeded];
                if (NSMaxY(self.content.visibleRect) + 3 < NSHeight(self.content.bounds))
                    Fail(@"End of page is unreachable.");
                [self.content scrollPoint:NSZeroPoint];
                [self.window display];
            }
            NSView *frame = self.window.contentView.superview;
            NSBitmapImageRep *rep = [frame bitmapImageRepForCachingDisplayInRect:frame.bounds];
            if (!rep)
                Fail(@"AppKit could not allocate a page image.");
            [frame cacheDisplayInRect:frame.bounds toBitmapImageRep:rep];
            NSData *png = [rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
            NSString *imagePath =
                [renderDir stringByAppendingPathComponent:[NSString stringWithFormat:@"page-%ld.png", (long)page]];
            if (![png writeToFile:imagePath atomically:YES])
                Fail(@"Cannot save a rendered UI page.");
            if ([env[@"AFP_TEST_WINDOW"] boolValue]) {
                NSString *path = [renderDir
                    stringByAppendingPathComponent:[NSString stringWithFormat:@"window-%ld.png", (long)page]];
                SaveTestWindow(self.window, path);
            }
            [passed addObject:@(page)];
        }
        [self validateInterfaceTransitions];
        [self validateKeyCommands];
        [self validateGuide:renderDir environment:env];
        // Exercise an actual child process with stdin redirected, but no server operation.
        NSDictionary *task = Run(@"/usr/bin/true", @[], 5, nil);
        if (![task[@"ok"] boolValue])
            Fail([@"Native process smoke test failed: " stringByAppendingString:S(task[@"out"])]);
        NSDictionary *helper = Run(HelperPath(), @[ @"--self-test" ], 15, nil);
        if (![helper[@"ok"] boolValue])
            Fail([@"Embedded helper self-test failed: " stringByAppendingString:S(helper[@"out"])]);
        if (!SaveJSON(@{
                @"ok" : @YES,
                @"version" : AFP_VERSION,
                @"pagesBuilt" : passed,
                @"processLaunch" : @YES,
                @"embeddedHelperSelfTest" : @YES,
                @"readOnlyDiscovery" : @YES,
                @"pageImages" : renderDir,
                @"accountRows" : @([self.users count]),
                @"selectionAndStateChecks" : @YES,
                @"keyCommands" : @YES,
                @"guideSteps" : @(AFPGuideCount),
                @"guideIllustrations" : @(self.guide.hasIllustrations),
                @"serverModified" : @NO,
                @"accountsModified" : @NO
            },
                      AFPSmokeReportPath))
            Fail(@"Cannot write the smoke-test result.");
    } @catch (NSException *e) {
        AFPRecordException(e);
        SaveJSON(@{@"ok" : @NO, @"pagesBuilt" : passed, @"error" : [e reason] ?: @"UI smoke test failed"},
                 AFPSmokeReportPath);
    }
    [[NSApplication sharedApplication] terminate:nil];
}

- (void)validateSmokeControls:(NSView *)view {
    [view setNeedsDisplay:YES]; // Include persistent header/navigation views in offscreen renders.
    if ([view isKindOfClass:[NSButton class]]) {
        NSButton *button = (NSButton *)view;
        if ([button action] && [button target] && ![[button target] respondsToSelector:[button action]])
            Fail([@"A UI action is unavailable: " stringByAppendingString:[button title]]);
    }
    if ([view isKindOfClass:[NSTableView class]]) {
        NSTableView *table = (NSTableView *)view;
        if (table.dataSource != self)
            return;
        NSInteger count = [self numberOfRowsInTableView:table];
        for (NSInteger row = 0; row < count; row++)
            for (NSTableColumn *column in [table tableColumns])
                (void)[self displayText:column table:table row:row];
    }
    for (NSView *child in [view subviews])
        [self validateSmokeControls:child];
}

- (NSApplicationTerminateReply)applicationShouldTerminate:(NSApplication *)application {
    if (AFPSmokeReportPath)
        return NSTerminateNow;
    if (self.busy || self.editing || self.quittingForegroundServer) {
        Alert(@"Wait for the current operation",
              @"An AFP Server operation is still in progress. Wait for its result before quitting.",
              @[ @"Keep app open" ]);
        return NSTerminateCancel;
    }
    if (!AFPForegroundServerActive())
        return NSTerminateNow;
    if (Alert(@"Stop the AFP server and quit?",
              @"This AFP server uses folder access kept open by the app. Quitting will stop Netatalk and disconnect "
              @"its clients. Save files and disconnect clients before continuing. Closing the window keeps the app "
              @"and server running.",
              @[ @"Stop Server and Quit", @"Cancel" ]) != NSAlertFirstButtonReturn)
        return NSTerminateCancel;
    self.quittingForegroundServer = YES;
    self.busy = YES;
    [self updateDisplay];
    [self performSelectorInBackground:@selector(stopForegroundServerForQuit:) withObject:nil];
    return NSTerminateLater;
}

- (void)stopForegroundServerForQuit:(id)sender {
    @autoreleasepool {
        NSDictionary *result;
        @try {
            result = AFPStopForegroundServer();
        } @catch (NSException *exception) {
            result = @{
                @"ok" : @NO,
                @"message" : @"The AFP server could not be stopped.",
                @"output" : [exception reason] ?: @"Unknown stop error"
            };
        }
        [self performSelectorOnMainThread:@selector(finishForegroundServerQuit:) withObject:result waitUntilDone:NO];
    }
}

- (void)finishForegroundServerQuit:(NSDictionary *)result {
    self.busy = NO;
    self.quittingForegroundServer = NO;
    BOOL stopped = [result[@"ok"] boolValue] && !AFPForegroundServerActive();
    if (!stopped) {
        Log([NSString stringWithFormat:@"App quit cancelled: %@\n%@", S(result[@"message"]), S(result[@"output"])]);
        Alert(@"AFP Server is staying open",
              [NSString
                  stringWithFormat:
                      @"The server stop did not complete. Review Activity & Diagnostics before trying again.\n\n%@",
                      S(result[@"output"])],
              @[ @"OK" ]);
        [self updateDisplay];
    }
    [[NSApplication sharedApplication] replyToApplicationShouldTerminate:stopped];
}

- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)app {
    return NO;
}

- (BOOL)applicationShouldHandleReopen:(NSApplication *)app hasVisibleWindows:(BOOL)visible {
    [self.window makeKeyAndOrderFront:nil];
    return YES;
}

- (void)buildWindow {
    self.window = [[NSWindow alloc]
        initWithContentRect:NSMakeRect(0, 0, 984, 686)
                  styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable |
                            NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView
                    backing:NSBackingStoreBuffered
                      defer:NO];
    self.window.minSize = NSMakeSize(814, 524);
    self.window.releasedWhenClosed = NO;
    self.window.delegate = self;
    self.window.autorecalculatesKeyViewLoop = YES;
    self.window.toolbarStyle = NSWindowToolbarStyleUnified;
    self.window.title = PageTitles().firstObject;
    self.window.subtitle = @"AFP Server";

    self.split = [NSSplitViewController new];
    self.root = self.split.splitView;
    self.root.vertical = YES;
    self.root.dividerStyle = NSSplitViewDividerStyleThin;
    self.root.frame = NSMakeRect(0, 0, 984, 686);
    NSViewController *source = [NSViewController new];
    NSScrollView *list = [NSScrollView new];
    list.drawsBackground = NO;
    list.hasVerticalScroller = YES;
    list.autohidesScrollers = YES;
    self.sidebar = [[NSTableView alloc] initWithFrame:NSMakeRect(0, 0, 155, 500)];
    self.sidebar.tag = 10;
    self.sidebar.headerView = nil;
    self.sidebar.style = NSTableViewStyleSourceList;
    self.sidebar.rowSizeStyle = NSTableViewRowSizeStyleMedium;
    self.sidebar.columnAutoresizingStyle = NSTableViewUniformColumnAutoresizingStyle;
    self.sidebar.allowsTypeSelect = YES;
    self.sidebar.allowsEmptySelection = NO;
    self.sidebar.allowsColumnReordering = NO;
    self.sidebar.floatsGroupRows = NO;
    self.sidebar.accessibilityLabel = @"AFP Server sections";
    NSTableColumn *column = [[NSTableColumn alloc] initWithIdentifier:@"section"];
    column.width = 148;
    column.resizingMask = NSTableColumnAutoresizingMask;
    [self.sidebar addTableColumn:column];
    self.sidebar.delegate = self;
    self.sidebar.dataSource = self;
    list.documentView = self.sidebar;
    self.sidebar.autoresizingMask = NSViewWidthSizable;
    source.view = list;
    NSSplitViewItem *side = [NSSplitViewItem sidebarWithViewController:source];
    side.minimumThickness = 192;
    side.maximumThickness = 264;
    side.preferredThicknessFraction = 0.212;
    side.canCollapse = YES;
    [self.split addSplitViewItem:side];

    NSViewController *detail = [NSViewController new];
    detail.view = [NSView new];
    self.scroller = [NSScrollView new];
    self.scroller.translatesAutoresizingMaskIntoConstraints = NO;
    self.scroller.hasVerticalScroller = YES;
    self.scroller.autohidesScrollers = YES;
    self.scroller.drawsBackground = NO;
    self.scroller.automaticallyAdjustsContentInsets = NO;
    [detail.view addSubview:self.scroller];
    [NSLayoutConstraint activateConstraints:@[
        [self.scroller.leadingAnchor constraintEqualToAnchor:detail.view.leadingAnchor],
        [self.scroller.trailingAnchor constraintEqualToAnchor:detail.view.trailingAnchor],
        [self.scroller.topAnchor constraintEqualToAnchor:detail.view.safeAreaLayoutGuide.topAnchor],
        [self.scroller.bottomAnchor constraintEqualToAnchor:detail.view.bottomAnchor]
    ]];
    NSSplitViewItem *main = [NSSplitViewItem splitViewItemWithViewController:detail];
    main.minimumThickness = 608;
    [self.split addSplitViewItem:main];
    self.window.contentViewController = self.split;
    self.window.initialFirstResponder = self.sidebar;
    [self.sidebar sizeLastColumnToFit];
    NSToolbar *toolbar = [[NSToolbar alloc] initWithIdentifier:@"AFPServerToolbar"];
    toolbar.delegate = self;
    toolbar.displayMode = NSToolbarDisplayModeIconOnly;
    self.window.toolbar = toolbar;
    [self.window setContentSize:NSMakeSize(984, 686)];
    [self.window center];
    if (!AFPSmokeReportPath)
        [self.window setFrameAutosaveName:@"AFPServerWorkspace"];
    [self buildMenus];
}

- (NSArray *)toolbarDefaultItemIdentifiers:(NSToolbar *)toolbar {
    return @[
        NSToolbarToggleSidebarItemIdentifier, NSToolbarSidebarTrackingSeparatorItemIdentifier,
        NSToolbarFlexibleSpaceItemIdentifier, @"Refresh", NSToolbarSpaceItemIdentifier, @"Power"
    ];
}

- (NSArray *)toolbarAllowedItemIdentifiers:(NSToolbar *)toolbar {
    return [self toolbarDefaultItemIdentifiers:toolbar];
}

- (NSToolbarItem *)toolbar:(NSToolbar *)toolbar
        itemForItemIdentifier:(NSString *)identifier
    willBeInsertedIntoToolbar:(BOOL)inserted {
    NSToolbarItem *item = [[NSToolbarItem alloc] initWithItemIdentifier:identifier];
    item.target = self;
    item.bordered = YES;
    item.autovalidates = NO;
    if ([identifier isEqual:@"Refresh"]) {
        item.label = @"Refresh";
        item.toolTip = @"Refresh server status (⌘R)";
        item.image = Symbol(@"arrow.clockwise", @"Refresh");
        item.action = @selector(refresh:);
        self.refreshItem = item;
    } else if ([identifier isEqual:@"Power"]) {
        item.label = @"Start Server";
        item.title = item.label;
        item.action = @selector(serverAction:);
        item.tag = 1;
        self.powerItem = item;
    } else
        return nil;
    item.paletteLabel = item.label;
    return item;
}

- (NSMenu *)submenu:(NSString *)name in:(NSMenu *)parent {
    NSMenu *menu = [[NSMenu alloc] initWithTitle:name];
    [parent addItemWithTitle:name action:NULL keyEquivalent:@""].submenu = menu;
    return menu;
}

- (NSMenuItem *)command:(NSString *)label menu:(NSMenu *)menu key:(NSString *)shortcut action:(SEL)action {
    NSMenuItem *item = [menu addItemWithTitle:label action:action keyEquivalent:shortcut];
    item.target = self;
    return item;
}

- (void)addServerCommands:(NSMenu *)menu {
    for (NSInteger n = 1; n <= 3; n++) {
        NSMenuItem *entry = [self command:@[ @"Start Server", @"Stop Server…", @"Restart Server…" ][n - 1]
                                     menu:menu
                                      key:@""
                                   action:@selector(serverAction:)];
        entry.tag = n;
    }
}

- (void)buildMenus {
    NSMenu *bar = [NSMenu new];
    NSMenu *app = [self submenu:@"AFP Server" in:bar];
    [app addItemWithTitle:@"About AFP Server" action:@selector(orderFrontStandardAboutPanel:) keyEquivalent:@""];
    [app addItem:NSMenuItem.separatorItem];
    [self command:@"Settings…" menu:app key:@"," action:@selector(navigate:)].tag = 5;
    [self command:@"Uninstall AFP Server…" menu:app key:@"" action:@selector(uninstallApp:)];
    [app addItem:NSMenuItem.separatorItem];
    [app addItemWithTitle:@"Hide AFP Server" action:@selector(hide:) keyEquivalent:@"h"];
    [app addItemWithTitle:@"Hide Others" action:@selector(hideOtherApplications:) keyEquivalent:@"h"]
        .keyEquivalentModifierMask = NSEventModifierFlagOption | NSEventModifierFlagCommand;
    [app addItemWithTitle:@"Show All" action:@selector(unhideAllApplications:) keyEquivalent:@""];
    [app addItem:NSMenuItem.separatorItem];
    [app addItemWithTitle:@"Quit AFP Server" action:@selector(terminate:) keyEquivalent:@"q"];
    NSMenu *server = [self submenu:@"Server" in:bar];
    [self addServerCommands:server];
    [server addItem:NSMenuItem.separatorItem];
    [self command:@"Refresh" menu:server key:@"r" action:@selector(refresh:)];
    [self command:@"Copy AFP Address" menu:server key:@"" action:@selector(copyAddress:)];
    [self command:@"Administrator Snapshot…" menu:server key:@"" action:@selector(adminRefresh:)];
    [server addItem:NSMenuItem.separatorItem];
    [server addItemWithTitle:@"Close Window" action:@selector(performClose:) keyEquivalent:@"w"];
    NSMenu *edit = [self submenu:@"Edit" in:bar];
    [edit addItemWithTitle:@"Undo" action:@selector(undo:) keyEquivalent:@"z"];
    [edit addItemWithTitle:@"Redo" action:@selector(redo:) keyEquivalent:@"Z"];
    [edit addItem:NSMenuItem.separatorItem];
    [edit addItemWithTitle:@"Cut" action:@selector(cut:) keyEquivalent:@"x"];
    [edit addItemWithTitle:@"Copy" action:@selector(copy:) keyEquivalent:@"c"];
    [edit addItemWithTitle:@"Paste" action:@selector(paste:) keyEquivalent:@"v"];
    [edit addItemWithTitle:@"Select All" action:@selector(selectAll:) keyEquivalent:@"a"];
    NSMenu *view = [self submenu:@"View" in:bar];
    [view addItemWithTitle:@"Toggle Sidebar" action:@selector(toggleSidebar:) keyEquivalent:@"s"]
        .keyEquivalentModifierMask = NSEventModifierFlagControl | NSEventModifierFlagCommand;
    [view addItem:NSMenuItem.separatorItem];
    NSInteger digit = 0;
    for (id n in SidebarItems()) {
        if (![n isKindOfClass:NSNumber.class])
            continue;
        NSInteger page = [n integerValue];
        [self command:PageTitles()[page] menu:view key:@(++digit).stringValue action:@selector(navigate:)].tag = page;
    }
    NSMenu *window = [self submenu:@"Window" in:bar];
    [window addItemWithTitle:@"Minimize" action:@selector(performMiniaturize:) keyEquivalent:@"m"];
    [window addItemWithTitle:@"Zoom" action:@selector(performZoom:) keyEquivalent:@""];
    [self command:@"Show AFP Server" menu:window key:@"0" action:@selector(showWindow:)];
    NSMenu *help = [self submenu:@"Help" in:bar];
    [self command:@"Connect from Mac OS 9…" menu:help key:@"?" action:@selector(showGuide:)];
    NSApp.helpMenu = help;
    NSApp.windowsMenu = window;
    NSApp.mainMenu = bar;
    if (AFPSmokeReportPath)
        return;
    self.statusItem = [NSStatusBar.systemStatusBar statusItemWithLength:NSVariableStatusItemLength];
    self.statusItem.button.title = @"AFP";
    NSMenu *status = [[NSMenu alloc] initWithTitle:@"AFP Server"];
    [self command:@"Open AFP Server" menu:status key:@"" action:@selector(showWindow:)];
    [status addItem:NSMenuItem.separatorItem];
    [self addServerCommands:status];
    [status addItem:NSMenuItem.separatorItem];
    [status addItemWithTitle:@"Quit AFP Server…" action:@selector(terminate:) keyEquivalent:@""];
    self.statusItem.menu = status;
}

- (BOOL)canRunServerAction:(NSInteger)tag {
    if (self.busy || self.editing || ![self.snapshot[@"processStatusKnown"] boolValue])
        return NO;
    BOOL running = [self.snapshot[@"running"] boolValue];
    if (tag == 1)
        return !running && [S(self.snapshot[@"binary"]) length] && [S(self.snapshot[@"config"]) length];
    return running;
}

- (BOOL)validateMenuItem:(NSMenuItem *)item {
    SEL action = item.action;
    if (action == @selector(serverAction:))
        return [self canRunServerAction:item.tag];
    if (action == @selector(navigate:)) {
        if (item.keyEquivalent.length && ![item.keyEquivalent isEqual:@","])
            item.state = item.tag == self.page ? NSControlStateValueOn : NSControlStateValueOff;
        return !self.editing;
    }
    if (action == @selector(copyAddress:))
        return [self currentAddress].length > 0;
    if (action == @selector(showWindow:) || action == @selector(showGuide:))
        return YES;
    return !self.busy && !self.editing;
}

- (void)showWindow:(id)sender {
    [self.window makeKeyAndOrderFront:nil];
    if (@available(macOS 14.0, *))
        [NSApp activate];
    else
        [NSApp activateIgnoringOtherApps:YES];
}

- (void)navigate:(id)sender {
    if (!self.window.visible && !AFPSmokeReportPath)
        [self showWindow:nil];
    [self goToPage:[sender tag]];
}

- (void)goToPage:(NSInteger)page {
    if (page < 0 || page >= PageTitles().count || self.page == page)
        return;
    self.page = page;
    [self drawPage];
    if (AFPSmokeReportPath)
        return;
    if (page == 7 && (!self.packageStatus.count ||
                      ([self dailyUpdatesEnabled] && AFPStalePackageCheck(self.snapshot, self.packageStatus))))
        [self checkUpdates:nil];
    if (page == 3 && !self.busy)
        [self beginJob:@{@"kind" : @"users"}];
}

- (NSDictionary *)selectedShare {
    NSString *sel = S(self.prefs[@"selectedSection"]);
    for (NSDictionary *s in self.snapshot[@"shares"])
        if ([[S(s[@"section"]) lowercaseString] isEqualToString:[sel lowercaseString]])
            return s;
    return nil;
}

- (NSDictionary *)connectionSnapshot {
    if (self.adminSnapshot && [self.snapshot[@"running"] boolValue] &&
        (![self.snapshot[@"sessionsReadable"] boolValue] || ![(NSArray *)self.snapshot[@"sockets"] count]))
        return self.adminSnapshot;
    return self.snapshot;
}

- (NSInteger)numberOfRowsInTableView:(NSTableView *)table {
    if (table == self.sidebar)
        return SidebarItems().count;
    return [(AFPList *)table records].count;
}

- (BOOL)tableView:(NSTableView *)table isGroupRow:(NSInteger)row {
    return table == self.sidebar && [SidebarItems()[row] isKindOfClass:NSString.class];
}

- (BOOL)tableView:(NSTableView *)table shouldSelectRow:(NSInteger)row {
    return ![self tableView:table isGroupRow:row];
}

- (CGFloat)tableView:(NSTableView *)table heightOfRow:(NSInteger)row {
    if (table == self.sidebar)
        return [self tableView:table isGroupRow:row] ? (row == 0 ? 28 : 40) : 32;
    return table.tag == 11 ? 48 : 30;
}

- (NSString *)displayText:(NSTableColumn *)column table:(NSTableView *)table row:(NSInteger)row {
    if (table == self.sidebar) {
        id n = SidebarItems()[row];
        if ([n isKindOfClass:NSString.class])
            return n;
        if ([n integerValue] == 7 && self.updateIndicated)
            return @"Update Available";
        return [n integerValue] == 6 ? @"Activity" : PageTitles()[[n integerValue]];
    }
    NSDictionary *entry = [(AFPList *)table records][row];
    if ([column.identifier isEqual:@"access"])
        return YesValue(entry[@"options"][@"read only"]) ? @"Read only" : @"Read & write";
    if ([column.identifier isEqual:@"managed"])
        return [entry[@"managed"] boolValue] ? @"Sharing account" : @"Local account";
    return S(entry[column.identifier]);
}

- (NSView *)tableView:(NSTableView *)table viewForTableColumn:(NSTableColumn *)column row:(NSInteger)row {
    BOOL side = table == self.sidebar, group = [self tableView:table isGroupRow:row];
    BOOL folder = table.tag == 11 && [column.identifier isEqual:@"name"];
    BOOL account = table.tag == 14 && [column.identifier isEqual:@"name"];
    NSString *title = [self displayText:column table:table row:row];
    // The source list has just ten rows. Build distinct group and leaf cells
    // so accessibility, tint, and configuration never leak between them.
    NSTableCellView *cell = [NSTableCellView new];
    cell.identifier = column.identifier;
    NSTextField *label = Type(title, group ? 11 : 13, (group || folder) ? NSFontWeightSemibold : NSFontWeightRegular);
    cell.textField = label;
    if (group)
        label.textColor = NSColor.secondaryLabelColor;
    if ([column.identifier isEqual:@"path"])
        label.lineBreakMode = NSLineBreakByTruncatingMiddle;
    NSMutableArray *parts = [NSMutableArray array];
    if ((side && !group) || folder || account) {
        NSArray *icons = @[
            @"macwindow", @"folder", @"network", @"person.2", @"externaldrive", @"gearshape", @"waveform.path.ecg",
            @"arrow.down.circle"
        ];
        NSImageView *icon =
            [NSImageView imageViewWithImage:Symbol(side ? icons [[SidebarItems() [row] integerValue]]
                                                        : (account ? @"person.crop.circle" : @"folder.fill"),
                                                   nil)];
        icon.symbolConfiguration = [NSImageSymbolConfiguration configurationWithPointSize:folder ? 22 : 15
                                                                                   weight:NSFontWeightRegular];
        icon.contentTintColor = account ? NSColor.secondaryLabelColor : NSColor.controlAccentColor;
        [icon setAccessibilityElement:NO];
        PinWidth(icon, folder ? 28 : 20);
        cell.imageView = icon;
        [parts addObject:icon];
    }
    if (folder) {
        NSDictionary *entry = [(AFPList *)table records][row];
        NSTextField *path = Type([S(entry[@"path"]) stringByAbbreviatingWithTildeInPath], 12, NSFontWeightRegular);
        path.textColor = NSColor.secondaryLabelColor;
        path.lineBreakMode = NSLineBreakByTruncatingMiddle;
        NSStackView *info = Stack(YES, 2, @[ label, path ]);
        [label.widthAnchor constraintEqualToAnchor:info.widthAnchor].active = YES;
        [path.widthAnchor constraintEqualToAnchor:info.widthAnchor].active = YES;
        [parts addObject:info];
        cell.toolTip = [NSString stringWithFormat:@"%@\n%@", title, entry[@"path"]];
    } else {
        [parts addObject:label];
        cell.toolTip = title;
    }
    NSStackView *line = Stack(NO, side ? 7 : 9, parts);
    [cell addSubview:line];
    [NSLayoutConstraint activateConstraints:@[
        [line.leadingAnchor constraintEqualToAnchor:cell.leadingAnchor constant:side ? 2 : 4],
        [line.trailingAnchor constraintEqualToAnchor:cell.trailingAnchor constant:-3],
        [line.centerYAnchor constraintEqualToAnchor:cell.centerYAnchor constant:group && row != 0 ? 5 : 0]
    ]];
    return cell;
}

- (NSString *)tableView:(NSTableView *)table
    typeSelectStringForTableColumn:(NSTableColumn *)column
                               row:(NSInteger)row {
    return [self displayText:column table:table row:row];
}

- (void)tableViewSelectionDidChange:(NSNotification *)note {
    NSTableView *table = note.object;
    if (table == self.sidebar) {
        NSInteger row = table.selectedRow;
        if (row >= 0 && ![self tableView:table isGroupRow:row])
            [self goToPage:[SidebarItems()[row] integerValue]];
    } else if (![(AFPList *)table updating])
        [self updateSelection];
}

- (AFPList *)table:(NSInteger)tag name:(NSString *)name columns:(NSArray *)spec {
    NSScrollView *scroll = [NSScrollView new];
    scroll.hasVerticalScroller = YES;
    scroll.hasHorizontalScroller = YES;
    scroll.autohidesScrollers = YES;
    scroll.borderType = NSBezelBorder;
    AFPList *table = [[AFPList alloc] initWithFrame:NSMakeRect(0, 0, 622, 150)];
    table.tag = tag;
    table.accessibilityLabel = name;
    table.style = NSTableViewStyleFullWidth;
    table.allowsMultipleSelection = NO;
    table.usesAlternatingRowBackgroundColors = NO;
    table.intercellSpacing = NSMakeSize(4, 2);
    table.gridStyleMask = NSTableViewSolidHorizontalGridLineMask;
    table.gridColor = NSColor.separatorColor;
    table.columnAutoresizingStyle = NSTableViewFirstColumnOnlyAutoresizingStyle;
    for (NSArray *s in spec) {
        NSTableColumn *column = [[NSTableColumn alloc] initWithIdentifier:s[0]];
        column.title = s[1];
        column.minWidth = [s[3] doubleValue];
        column.width = [s[2] doubleValue];
        column.resizingMask =
            NSTableColumnUserResizingMask | (s == spec.firstObject ? NSTableColumnAutoresizingMask : 0);
        column.editable = NO;
        [table addTableColumn:column];
    }
    table.delegate = self;
    table.dataSource = self;
    scroll.documentView = table;
    table.height = [scroll.heightAnchor constraintEqualToConstant:150];
    table.height.active = YES;
    // Keep an empty table's column structure visible. The explanatory label
    // belongs to the clip view rather than a synthetic or selectable record.
    table.empty = Type(@"", 13, NSFontWeightRegular);
    table.empty.textColor = NSColor.secondaryLabelColor;
    table.empty.translatesAutoresizingMaskIntoConstraints = NO;
    [scroll.contentView addSubview:table.empty];
    [NSLayoutConstraint activateConstraints:@[
        [table.empty.centerXAnchor constraintEqualToAnchor:scroll.contentView.centerXAnchor],
        [table.empty.centerYAnchor constraintEqualToAnchor:scroll.contentView.centerYAnchor]
    ]];
    return table;
}

- (NSDictionary *)selectionIn:(AFPList *)table {
    NSInteger index = table.selectedRow;
    return table && index >= 0 && index < table.records.count ? table.records[index] : nil;
}

- (void)populate:(AFPList *)table records:(NSArray *)rows empty:(NSString *)message {
    if (!table)
        return;
    rows = rows ?: @[];
    table.empty.stringValue = message;
    table.empty.hidden = rows.count > 0;
    table.gridStyleMask = rows.count ? NSTableViewSolidHorizontalGridLineMask : NSTableViewGridNone;
    BOOL isFolder = table.tag == 11;
    CGFloat height = isFolder ? MAX(128, MIN(5, rows.count) * 50 + 30)
                              : MAX(108, MIN(table.tag == 14 ? 9 : 5, rows.count) * 32 + 30);
    table.height.constant = height;
    if (isFolder) {
        NSMutableArray *details = [NSMutableArray array];
        for (NSDictionary *folder in rows) {
            NSMutableDictionary *detail = [folder mutableCopy];
            detail[@"permission"] = [self accessStatus:folder];
            [details addObject:detail];
        }
        rows = details;
    }
    if ([table.records isEqualToArray:rows])
        return;
    BOOL first = table.records == nil;
    NSDictionary *previous = [self selectionIn:table];
    NSInteger row = AFPMatchingRow(table.tag, previous, rows);
    if (isFolder && first && self.page == 1 && rows.count)
        row = MAX(0, AFPMatchingRow(11, [self selectedShare], rows));
    table.updating = YES;
    table.records = rows;
    [table reloadData];
    if (row >= 0)
        [table selectRowIndexes:[NSIndexSet indexSetWithIndex:row] byExtendingSelection:NO];
    else
        [table deselectAll:nil];
    table.updating = NO;
}

- (NSString *)accessStatus:(NSDictionary *)entry {
    NSString *path = FolderAccessPath(S(entry[@"path"]));
    if (self.folderAccessChecks[path] && ![self.folderAccessChecks[path][@"ok"] boolValue])
        return @"Blocked";
    if ([self.folderHelperChecks[path][@"ok"] boolValue] && self.foregroundStartupVerified)
        return @"Checked at start";
    if (self.folderAccessChecks[path])
        return @"App checked";
    if (self.folderAccessURLs[path])
        return @"Access saved";
    // A saved record alone does not establish access to a folder.
    if ([self.prefs[@"folderAccessBookmarks"] isKindOfClass:NSDictionary.class] &&
        self.prefs[@"folderAccessBookmarks"][path])
        return @"Saved, unchecked";
    return ProtectedFolderName(path).length ? @"Access needed" : @"Not required";
}

- (void)updateSelection {
    NSDictionary *share = [self selectionIn:self.sharesTable], *target = self.selectedShare;
    BOOL ready = !self.busy;
    if (self.page == 1) {
        NSString *path = S(share[@"path"]), *name = S(share[@"name"]);
        BOOL current = share && [S(share[@"section"]) isEqual:target[@"section"]];
        DisplayValue(self.shareTitle, share ? name : @"Select a shared folder");
        DisplayValue(self.sharePath, share ? path : @"");
        DisplayValue(self.shareSection, share ? S(share[@"section"]) : @"");
        NSString *area = ProtectedFolderName(path);
        NSString *description = area.length
                                    ? [NSString stringWithFormat:@"%@ is protected by macOS. Grant access to this "
                                                                 @"folder, then keep AFP Server open while sharing.",
                                                                 area]
                                    : @"AFP account rules and folder permissions also apply.";
        NSString *check = [self accessStatus:share];
        if ([check isEqual:@"Checked at start"])
            description =
                @"The server helper checked this folder at startup. Confirm that your Classic Mac can open it.";
        else if ([check isEqual:@"App checked"] || [check isEqual:@"Access saved"] ||
                 [check isEqual:@"Saved, unchecked"])
            description = @"Folder permission is saved. The helper checks access at startup. Verify the share on "
                          @"your Classic Mac.";
        else if ([check isEqual:@"Blocked"])
            description = @"macOS blocked this folder. Grant access again before starting the server.";
        DisplayValue(self.folderAccessNote,
                     share ? description : @"Choose a row to see its folder, access and configuration.");
        self.revealButton.enabled = self.grantButton.enabled = ready && share;
        self.editButton.enabled = self.removeButton.enabled = ready && share && ![self protectedConfigurationInUse];
        self.sharesTable.doubleAction = self.editButton.enabled ? @selector(editShare:) : NULL;
        self.targetButton.enabled = ready && share && !current;
        self.addButton.enabled = ready && ![self protectedConfigurationInUse];
    }
    DisplayValue(self.targetLabel, target ? S(target[@"name"]) : @"Choose a share in Shares");
    self.disconnectButton.enabled = ready && [[self selectionIn:self.socketsTable][@"state"] isEqual:@"ESTABLISHED"];
    NSDictionary *user = [self selectionIn:self.accountsTable];
    self.passwordButton.enabled = self.deleteButton.enabled = ready && [user[@"managed"] boolValue];
    self.aclButton.enabled = ready && user && target;
    for (NSButton *button in self.maintenanceButtons)
        button.enabled = ready && target;
}

- (void)showShareFromOverview:(id)sender {
    NSDictionary *entry = [self selectionIn:self.sharesTable];
    [self goToPage:1];
    NSInteger row = AFPMatchingRow(11, entry, self.sharesTable.records);
    if (row >= 0) {
        [self.sharesTable selectRowIndexes:[NSIndexSet indexSetWithIndex:row] byExtendingSelection:NO];
        [self.sharesTable scrollRowToVisible:row];
    }
}

- (void)append:(NSView *)view gap:(CGFloat)gap {
    NSView *last = self.body.arrangedSubviews.lastObject;
    if (last)
        [self.body setCustomSpacing:gap afterView:last];
    [self.body addArrangedSubview:view];
    [view.widthAnchor constraintEqualToAnchor:self.body.widthAnchor].active = YES;
}

- (void)attachReadout:(NSTextView *)view minimum:(CGFloat)minimum gap:(CGFloat)gap {
    NSScrollView *scroll = view.enclosingScrollView;
    [self append:scroll gap:gap];
    [scroll.heightAnchor constraintGreaterThanOrEqualToConstant:minimum].active = YES;
    NSLayoutConstraint *fill = [scroll.bottomAnchor constraintEqualToAnchor:self.scroller.contentView.bottomAnchor
                                                                   constant:(self.page == 6 ? -72 : -30)];
    fill.priority = 200;
    fill.active = YES;
    NSLayoutConstraint *natural = [scroll.heightAnchor constraintEqualToConstant:minimum];
    natural.priority = 100;
    natural.active = YES;
}

- (void)drawPage {
    self.window.title = PageTitles()[self.page];
    NSUInteger index = [SidebarItems() indexOfObject:@(self.page)];
    if (self.sidebar.selectedRow != index)
        [self.sidebar selectRowIndexes:[NSIndexSet indexSetWithIndex:index] byExtendingSelection:NO];
    self.sharesTable = nil;
    self.sessionsTable = nil;
    self.socketsTable = nil;
    self.accountsTable = nil;
    self.activityText = nil;
    self.metadataText = nil;
    self.sessionRaw = nil;
    self.overviewWarnings = nil;
    self.connectionNote = nil;
    self.folderAccessNote = nil;
    self.updateInstalled = nil;
    self.updateLatest = nil;
    self.updateManager = nil;
    self.updateStatus = nil;
    self.updateChecked = nil;
    self.updateText = nil;
    self.updateCheckButton = nil;
    self.updateInstallButton = nil;
    self.updateReleaseButton = nil;
    self.updateSpinner = nil;
    self.maintenanceButtons = nil;
    self.targetLabel = nil;
    self.addButton = nil;
    self.adminButton = nil;
    self.content = [[AFPFlippedView alloc] initWithFrame:NSMakeRect(0, 0, 700, 400)];
    self.content.translatesAutoresizingMaskIntoConstraints = NO;
    self.scroller.documentView = self.content;
    self.body = Stack(YES, 10, @[]);
    self.addressesShown = nil;
    [self.content addSubview:self.body];
    NSClipView *clip = self.scroller.contentView;
    NSLayoutConstraint *desired = [self.body.widthAnchor constraintEqualToAnchor:self.content.widthAnchor
                                                                        constant:-56];
    desired.priority = NSLayoutPriorityDefaultHigh;
    [NSLayoutConstraint activateConstraints:@[
        [self.content.leadingAnchor constraintEqualToAnchor:clip.leadingAnchor],
        [self.content.topAnchor constraintEqualToAnchor:clip.topAnchor],
        [self.content.widthAnchor constraintEqualToAnchor:clip.widthAnchor],
        [self.body.topAnchor constraintEqualToAnchor:self.content.topAnchor constant:20],
        [self.body.bottomAnchor constraintEqualToAnchor:self.content.bottomAnchor constant:-28],
        [self.body.centerXAnchor constraintEqualToAnchor:self.content.centerXAnchor],
        [self.body.widthAnchor constraintLessThanOrEqualToConstant:(self.page == 6 || self.page == 2 ? 1400 : 900)],
        [self.body.widthAnchor constraintLessThanOrEqualToAnchor:self.content.widthAnchor constant:-48], desired
    ]];
    switch (self.page) {
    case 0:
        [self drawOverview];
        break;
    case 1:
        [self drawShares];
        break;
    case 2:
        [self drawConnections];
        break;
    case 3:
        [self drawAccounts];
        break;
    case 4:
        [self drawMetadata];
        break;
    case 5:
        [self drawSettings];
        break;
    case 6:
        [self drawActivity];
        break;
    case 7:
        [self drawUpdates];
        break;
    }
    [self updateDisplay];
    [self.content scrollPoint:NSZeroPoint];
}

- (void)drawFolderTable {
    self.sharesTable = [self table:11
                              name:@"Configured AFP shares"
                           columns:@[
                               @[ @"name", @"Shared Folder", @322, @246 ], @[ @"access", @"AFP Access", @116, @102 ],
                               @[ @"permission", @"App Permission", @154, @130 ]
                           ]];
    self.sharesTable.target = self;
    self.sharesTable.doubleAction = self.page == 0 ? @selector(showShareFromOverview:) : @selector(editShare:);
    [self append:self.sharesTable.enclosingScrollView gap:10];
}

- (NSButton *)linkTo:(NSInteger)page title:(NSString *)title {
    NSButton *button = Action(title, self, @selector(navigate:));
    button.tag = page;
    return button;
}

- (void)showGuide:(id)sender {
    if (!self.guide)
        self.guide = [AFPConnectionGuide new];
    [self.guide showForSnapshot:self.snapshot address:[self currentAddress]];
}

- (void)drawOverview {
    NSImageView *mac = [NSImageView imageViewWithImage:AFPClassicHostImage()];
    [mac setAccessibilityElement:NO];
    PinWidth(mac, 96);
    [mac.heightAnchor constraintEqualToConstant:88].active = YES;
    self.hostTitle = Type(@"AFP Server", 24, NSFontWeightSemibold);
    self.hostTitle.selectable = YES;
    self.hostVersion = Type(@"", 13, NSFontWeightRegular);
    self.hostVersion.textColor = NSColor.secondaryLabelColor;
    self.hostState = Type(@"", 13, NSFontWeightMedium);
    self.hostStateIcon = [NSImageView new];
    self.hostStateIcon.symbolConfiguration =
        [NSImageSymbolConfiguration configurationWithPointSize:11 weight:NSFontWeightMedium];
    [self.hostStateIcon setAccessibilityElement:NO];
    NSStackView *status = Stack(NO, 6, @[ self.hostStateIcon, self.hostState ]);
    NSStackView *host = Stack(YES, 5, @[ self.hostTitle, status, self.hostVersion ]);
    [self.hostTitle.widthAnchor constraintLessThanOrEqualToAnchor:host.widthAnchor].active = YES;
    [host setContentHuggingPriority:100 forOrientation:NSLayoutConstraintOrientationHorizontal];
    self.hostUpdate = [self linkTo:7 title:@"Open Updates"];
    [self append:Stack(NO, 20, @[ mac, host, Space(), self.hostUpdate ]) gap:0];
    [self append:Rule() gap:18];
    self.addressButton = Action(@"Copy AFP Address", self, @selector(copyAddress:));
    self.addressText = Type(@"", 16, NSFontWeightMedium);
    self.addressText.font = [NSFont monospacedDigitSystemFontOfSize:16 weight:NSFontWeightMedium];
    self.addressText.selectable = YES;
    self.addressPopup = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    self.addressPopup.accessibilityLabel = @"Network interface";
    [self.addressPopup setContentCompressionResistancePriority:249
                                                forOrientation:NSLayoutConstraintOrientationHorizontal];
    self.addressPopup.target = self;
    self.addressPopup.action = @selector(chooseAddress:);
    self.addressInterface = Type(@"", 13, NSFontWeightRegular);
    self.addressInterface.textColor = NSColor.secondaryLabelColor;
    NSButton *guide = Action(@"Connection Guide…", self, @selector(showGuide:));
    guide.image = Symbol(@"book", nil);
    guide.imagePosition = NSImageLeading;
    guide.toolTip = @"Follow the steps in the Mac OS 9 Chooser (⌘?)";
    [self append:Row(@[ Title(@"Connect from Mac OS 9"), Space(), guide ]) gap:20];
    [self append:Row(@[ self.addressText, self.addressInterface, self.addressPopup, Space(), self.addressButton ])
             gap:10];
    self.addressHelp = Caption(@"");
    [self append:self.addressHelp gap:6];
    [self append:Row(@[
              Title(@"Shared Folders"), Space(), Action(@"Manage Shares", self, @selector(showShareFromOverview:))
          ])
             gap:26];
    [self drawFolderTable];
    self.folderAccessNote = Caption(@"");
    [self append:self.folderAccessNote gap:10];
    self.overviewWarnings = Caption(@"");
    self.overviewWarnings.textColor = NSColor.labelColor;
    [self append:self.overviewWarnings gap:12];
    [self append:Rule() gap:20];
    self.sessionCount = Value();
    self.adminButton = Action(@"Administrator Snapshot…", self, @selector(adminRefresh:));
    [self append:Row(@[ self.sessionCount, Space(), self.adminButton ]) gap:14];
    self.listenerInfo = Caption(@"");
    [self append:self.listenerInfo gap:5];
}

- (void)drawLockHint {
    self.lockHint =
        Caption(@"Stop the server to edit this configuration. Protected folders use this app while sharing.");
    [self append:self.lockHint gap:8];
}

- (BOOL)protectedConfigurationInUse {
    return AFPForegroundServerActive() ||
           ([self.snapshot[@"running"] boolValue] && [self sharesNeedAppFolderAccess:self.snapshot[@"shares"]]);
}

- (void)drawShares {
    self.addButton = Action(@"Add Share…", self, @selector(addShare:));
    self.addButton.image = Symbol(@"plus", nil);
    self.addButton.imagePosition = NSImageLeading;
    [self append:Row(@[ Title(@"Configured Shares"), Space(), self.addButton ]) gap:0];
    [self drawLockHint];
    [self drawFolderTable];
    self.editButton = Action(@"Edit…", self, @selector(editShare:));
    self.removeButton = Action(@"Remove…", self, @selector(removeShare:));
    self.revealButton = Action(@"Show in Finder", self, @selector(openShare:));
    [self append:Row(@[ self.editButton, self.removeButton, Space(), self.revealButton ]) gap:12];
    [self append:Rule() gap:22];
    self.shareTitle = Type(@"", 17, NSFontWeightSemibold);
    self.sharePath = Caption(@"");
    self.sharePath.textColor = NSColor.labelColor;
    self.sharePath.lineBreakMode = NSLineBreakByCharWrapping;
    self.shareSection = Value();
    [self append:self.shareTitle gap:18];
    [self append:Row(@[ Key(@"Folder"), self.sharePath ]) gap:12];
    [self append:Row(@[ Key(@"Config section"), self.shareSection ]) gap:10];
    self.folderAccessNote = Caption(@"");
    self.grantButton = Action(@"Grant Folder Access…", self, @selector(grantFolderAccess:));
    [self.folderAccessNote setContentHuggingPriority:100 forOrientation:NSLayoutConstraintOrientationHorizontal];
    [self append:Row(@[ Key(@"App permission"), self.folderAccessNote, self.grantButton ]) gap:12];
    [self append:Rule() gap:20];
    self.targetLabel = Value();
    self.targetButton = Action(@"Set as Target", self, @selector(useShare:));
    [self append:Row(@[ Title(@"Accounts & Metadata"), Space(), self.targetButton ]) gap:16];
    [self append:Row(@[ Key(@"Current target"), self.targetLabel ]) gap:8];
    [self append:Caption(@"Account permissions and metadata tools use this share until you choose Set as Target.")
             gap:7];
}

- (void)drawConnections {
    self.connectionNote = Caption(@"");
    self.adminButton = Action(@"Administrator Snapshot…", self, @selector(adminRefresh:));
    [self append:Row(@[ Title(@"AFP Sessions"), Space(), self.adminButton ]) gap:0];
    [self append:self.connectionNote gap:6];
    self.sessionsTable = [self table:12
                                name:@"Authenticated AFP sessions"
                             columns:@[
                                 @[ @"user", @"Account", @107, @98 ], @[ @"client", @"Client", @132, @104 ],
                                 @[ @"volumes", @"Volumes", @139, @108 ], @[ @"state", @"State", @94, @78 ],
                                 @[ @"login", @"Login", @142, @100 ], @[ @"pid", @"PID", @64, @54 ]
                             ]];
    [self append:self.sessionsTable.enclosingScrollView gap:12];
    self.disconnectButton = Action(@"Disconnect…", self, @selector(disconnect:));
    [self append:Row(@[ Title(@"TCP Connections"), Space(), self.disconnectButton ]) gap:24];
    self.socketsTable = [self
          table:13
           name:@"TCP connections"
        columns:@[
            @[ @"remote", @"Client", @179, @135 ], @[ @"local", @"Server", @173, @135 ],
            @[ @"state", @"TCP State", @121, @110 ], @[ @"pid", @"PID", @68, @58 ], @[ @"uid", @"OS UID", @78, @60 ]
        ]];
    [self append:self.socketsTable.enclosingScrollView gap:10];
    [self append:Caption(@"The OS UID identifies a local process. Use AFP Sessions to see who signed in.") gap:8];
    [self append:Title(@"Session Report") gap:22];
    self.sessionRaw = Readout(@"Session report", @"");
    [self attachReadout:self.sessionRaw minimum:96 gap:10];
}

- (void)drawTarget {
    self.targetLabel = Value();
    self.targetLabel.font = [NSFont systemFontOfSize:14 weight:NSFontWeightMedium];
    [self.targetLabel setContentHuggingPriority:100 forOrientation:NSLayoutConstraintOrientationHorizontal];
    [self append:Row(@[ Key(@"Target share"), self.targetLabel, [self linkTo:1 title:@"Choose in Shares…"] ]) gap:12];
}

- (void)drawAccounts {
    self.addButton = Action(@"Add Account…", self, @selector(addAccount:));
    [self append:Row(@[ Title(@"Mac Accounts"), Space(), self.addButton ]) gap:0];
    self.accountsTable = [self table:14
                                name:@"Local and sharing accounts"
                             columns:@[
                                 @[ @"name", @"Account", @197, @135 ], @[ @"display", @"Full Name", @181, @128 ],
                                 @[ @"uid", @"UID", @72, @55 ], @[ @"managed", @"Type", @145, @126 ]
                             ]];
    [self append:self.accountsTable.enclosingScrollView gap:10];
    self.passwordButton = Action(@"Change Password…", self, @selector(changePassword:));
    self.deleteButton = Action(@"Remove Account…", self, @selector(deleteAccount:));
    [self append:Row(@[ self.passwordButton, self.deleteButton, Space() ]) gap:12];
    [self
        append:Caption(
                   @"Only sharing accounts created by AFP Server can be removed or have their password changed here.")
           gap:8];
    [self append:Rule() gap:22];
    [self append:Title(@"Folder Permissions") gap:18];
    [self drawTarget];
    [self append:Caption(@"Grant the selected account permission to use this folder in macOS. Check Allowed users in "
                         @"Shares → Edit and the login shell option in Settings separately.")
             gap:10];
    self.aclButton = Action(@"Grant Account Access…", self, @selector(grantACL:));
    [self append:Row(@[ self.aclButton, Space() ]) gap:12];
}

- (void)drawMetadata {
    [self drawTarget];
    [self append:Rule() gap:16];
    NSButton *inspect = Action(@"Inspect", self, @selector(inspectMetadata:));
    NSButton *restore = Action(@"Restore Missing…", self, @selector(repairMetadata:));
    NSButton *test = Action(@"Create Test File…", self, @selector(testMetadata:));
    NSButton *import = Action(@"Import…", self, @selector(importFiles:));
    NSButton *check = Action(@"Check…", self, @selector(checkCNID:));
    NSButton *repair = Action(@"Repair…", self, @selector(repairCNID:));
    self.maintenanceButtons = @[ inspect, restore, test, import, check, repair ];
    [self append:Title(@"Resource Forks & Finder Info") gap:18];
    [self
        append:
            Caption(
                @"Restore missing metadata from AppleDouble files after making a backup. Existing resource forks and "
                @"source files stay intact. Restoration waits until clients disconnect and their status is known.")
           gap:6];
    [self append:Row(@[ inspect, restore, Space(), test, import ]) gap:12];
    [self append:Rule() gap:20];
    [self append:Row(@[ Title(@"Catalog Database (CNID)"), Space(), check, repair ]) gap:14];
    [self append:Caption(
                     @"These operations require an offline server. Save any open files and disconnect clients first.")
             gap:6];
    [self append:Title(@"Last Report") gap:24];
    NSDictionary *last = JSONFile([SupportDir() stringByAppendingPathComponent:@"metadata-last-run.json"]);
    self.metadataText =
        Readout(@"Metadata results", last ? JSON(last) : @"Choose Inspect to read the metadata on this share.");
    [self attachReadout:self.metadataText minimum:156 gap:10];
}

- (void)drawActivity {
    [self append:Row(@[
              Title(@"Activity Log"), Space(), Action(@"Reload Log", self, @selector(refreshLog:)),
              Action(@"Run Diagnostics", self, @selector(diagnostics:))
          ])
             gap:0];
    self.activityText = Readout(@"Activity log", LogTail());
    [self attachReadout:self.activityText minimum:300 gap:12];
    [self.activityText scrollRangeToVisible:NSMakeRange(self.activityText.string.length, 0)];
    [self append:Row(@[
              Action(@"Logs & Backups", self, @selector(openLogs:)),
              Action(@"Show afp.conf", self, @selector(showConfig:)), Space()
          ])
             gap:14];
}

- (void)drawSettings {
    NSDictionary *g = self.snapshot[@"global"];
    self.configField = Value();
    DisplayValue(self.configField,
                 S(self.snapshot[@"config"]).length ? self.snapshot[@"config"] : @"No file selected");
    self.chooseConfigButton = Action(@"Choose File…", self, @selector(chooseConfig:));
    [self append:Row(@[ Title(@"Server Configuration"), Space(), self.chooseConfigButton ]) gap:0];
    [self append:self.configField gap:5];
    [self drawLockHint];
    self.nameField = Input(@"Server name", g[@"server name"]);
    self.portField = Input(@"TCP port", S(g[@"afp port"]).length ? g[@"afp port"] : @"548");
    PinWidth(self.portField, 82);
    [self append:Row(@[
              Key(@"Server name"), self.nameField, Type(@"TCP port", 13, NSFontWeightRegular), self.portField
          ])
             gap:18];
    self.uamField = Input(@"Login methods", S(g[@"uam list"]).length ? g[@"uam list"] : @"uams_dhx2.so");
    [self append:Row(@[ Key(@"Login methods"), self.uamField ]) gap:12];
    [self append:Caption(@"Use DHX2 by default. Keep legacy clients on a trusted local network. Never expose AFP to "
                         @"the internet.")
             gap:7];
    self.statsToggle = Option(@"Enable AFP session statistics", YesValue(g[@"afpstats"]), nil, NULL);
    self.statsGroup = Input(@"Statistics group", S(g[@"afpstats group"]).length ? g[@"afpstats group"] : @"admin");
    PinWidth(self.statsGroup, 132);
    [self append:Row(@[
              self.statsToggle, Space(), Type(@"Statistics group", 13, NSFontWeightRegular), self.statsGroup
          ])
             gap:14];
    self.shellToggle = Option(@"Allow sharing accounts without a login shell",
                              S(g[@"valid shellcheck"]).length && !YesValue(g[@"valid shellcheck"]), nil, NULL);
    [self append:self.shellToggle gap:10];
    self.saveSettingsButton = Action(@"Preview & Apply…", self, @selector(applySettings:));
    [self append:Row(@[ Space(), self.saveSettingsButton ]) gap:14];
    [self append:Rule() gap:18];
    [self append:Row(@[ Title(@"Startup"), Space(), Action(@"Login Items…", self, @selector(openLoginSettings:)) ])
             gap:15];
    SMAppService *agent = [SMAppService agentServiceWithPlistName:[AFP_AGENT stringByAppendingString:@".plist"]];
    self.appLogin = Option(@"Open AFP Server when I log in", ServiceState(SMAppService.mainAppService) == 1, self,
                           @selector(toggleLogin:));
    self.serverBoot = Option(@"Start Netatalk at system boot, before login", [self.snapshot[@"boot"] boolValue], self,
                             @selector(toggleBoot:));
    [self append:self.appLogin gap:9];
    [self append:self.serverBoot gap:10];
    self.startupHint = Caption(@"");
    [self append:self.startupHint gap:8];
    [self append:Rule() gap:20];
    [self append:Row(@[
              Title(@"Automatic Metadata Care"), Space(), Action(@"Worker Status", self, @selector(workerStatus:))
          ])
             gap:16];
    self.autoMetadata = Option(@"Check the target share every minute",
                               [self.prefs[@"automaticImport"] boolValue] && ServiceState(agent) == 1, self,
                               @selector(toggleMetadata:));
    [self append:self.autoMetadata gap:9];
    NSString *status =
        [NSString stringWithFormat:@"Agent: %@. Care pauses while clients are connected or their status is unknown.",
                                   ServiceStatus(agent)];
    [self append:Caption(status) gap:7];
    [self drawTarget];
    [self append:Rule() gap:20];
    [self append:Row(@[
              Action(@"Remove Legacy Agent…", self, @selector(removeOldAgent:)), Space(),
              Action(@"Uninstall AFP Server…", self, @selector(uninstallApp:))
          ])
             gap:16];
}

- (void)drawUpdates {
    self.updateStatus = Caption(@"");
    self.updateStatus.textColor = NSColor.labelColor;
    self.updateStatus.font = [NSFont systemFontOfSize:15 weight:NSFontWeightMedium];
    self.updateInstalled = Value();
    self.updateLatest = Value();
    self.updateManager = Caption(@"");
    self.updateChecked = Caption(@"");
    self.updateCheckButton = Action(@"Check Now", self, @selector(checkUpdates:));
    self.updateInstallButton = Action(@"Install Netatalk", self, @selector(installPackage:));
    self.updateReleaseButton = Action(@"Release Notes ↗", self, @selector(openPackageRelease:));
    self.updateSpinner = BusyIndicator();
    [self append:Row(@[ Title(@"Netatalk"), Space(), self.updateSpinner, self.updateCheckButton ]) gap:0];
    [self append:self.updateStatus gap:10];
    [self append:Row(@[ Key(@"Installed"), self.updateInstalled ]) gap:18];
    [self append:Row(@[ Key(@"Latest stable"), self.updateLatest ]) gap:10];
    [self append:self.updateManager gap:10];
    [self append:Row(@[ self.updateReleaseButton, Space(), self.updateInstallButton ]) gap:16];
    [self append:Rule() gap:20];
    [self append:Option(@"Check daily while AFP Server is open", [self dailyUpdatesEnabled], self,
                        @selector(toggleDailyUpdates:))
             gap:18];
    [self append:self.updateChecked gap:6];
    [self append:Caption(@"Updates require your approval. Stop the server before installing. The server stays "
                         @"stopped afterward.")
             gap:10];
    [self append:Title(@"Check Results") gap:22];
    self.updateText = Readout(@"Update details", @"");
    [self attachReadout:self.updateText minimum:106 gap:10];
}

- (void)updatePackageDisplay {
    NSDictionary *s = self.packageStatus;
    NSString *actual = AFPInstalledVersion(self.snapshot);
    BOOL mismatch = AFPStalePackageCheck(self.snapshot, s);
    BOOL available = !mismatch && [s[@"updateAvailable"] boolValue] && [s[@"ok"] boolValue];
    if (self.updateIndicated != available) {
        self.updateIndicated = available;
        [self.sidebar reloadDataForRowIndexes:[NSIndexSet indexSetWithIndex:[SidebarItems() indexOfObject:@7]]
                                columnIndexes:[NSIndexSet indexSetWithIndex:0]];
    }
    if (self.page == 0) {
        BOOL missing = self.snapshot.count && ![S(self.snapshot[@"binary"]) length];
        self.hostUpdate.hidden = !available && !missing;
        self.hostUpdate.title = missing ? @"Get Netatalk…" : @"Update Available…";
    }
    if (self.page != 7)
        return;
    NSString *installed = S(s[@"installedVersion"]), *latest = S(s[@"latestVersion"]), *action = S(s[@"action"]);
    BOOL valid = !mismatch && [s[@"ok"] boolValue], current = [action isEqual:@"current"] && valid;
    BOOL setup = current && [s[@"installed"] boolValue] && [s[@"pamReady"] isKindOfClass:NSNumber.class] &&
                 ![s[@"pamReady"] boolValue];
    BOOL canInstall =
        valid && [s[@"canInstall"] boolValue] && ([action isEqual:@"install"] || [action isEqual:@"update"] || setup);
    DisplayValue(self.updateInstalled,
                 actual.length ? actual
                               : ([self.snapshot objectForKey:@"binary"]
                                      ? ([S(self.snapshot[@"binary"]) length] ? @"Version unavailable" : @"Not found")
                                      : (installed.length ? installed : @"Not checked")));
    DisplayValue(self.updateLatest, latest.length
                                        ? (valid ? latest : [latest stringByAppendingString:@" (last known)"])
                                        : @"Not checked");
    NSString *manager = S(s[@"manager"]), *pam = S(s[@"pamMessage"]);
    if (mismatch) {
        pam = @"";
        manager = S(self.snapshot[@"brew"]).length ? @"homebrew" : @"";
    }
    NSString *route = [manager isEqual:@"homebrew"]
                          ? @"Managed by Homebrew."
                          : ([manager isEqual:@"source"] ? @"This installation is outside Homebrew."
                                                         : @"Check for a supported installation method.");
    DisplayValue(self.updateManager, pam.length ? [NSString stringWithFormat:@"%@ %@", route, pam] : route);
    NSString *status = S(s[@"message"]);
    if (!status.length)
        status = @"Choose Check Now to look for a stable release.";
    if (current)
        status = setup ? @"Finish setting up AFP authentication." : @"Netatalk was up to date at the last check.";
    if (available)
        status = [NSString stringWithFormat:@"Netatalk %@ is available.", latest];
    if (mismatch)
        status = @"The installed version has changed. Choose Check Now to compare releases.";
    if (self.updateChecking)
        status = @"Checking for a stable Netatalk release…";
    if (self.packageInstalling)
        status = self.packageSetupOnly ? @"Setting up AFP authentication…"
                                       : @"Installing Netatalk. This can take several minutes.";
    DisplayValue(self.updateStatus, status);
    self.updateInstallButton.title =
        setup ? @"Finish AFP Setup…" : ([action isEqual:@"update"] ? @"Update Netatalk…" : @"Install Netatalk…");
    self.updateInstallButton.hidden = (mismatch || (current && !setup) || !s.count) && !self.packageInstalling;
    self.updateInstallButton.enabled = canInstall && !self.busy && !self.updateChecking;
    self.updateCheckButton.enabled = !self.busy && !self.updateChecking;
    self.updateReleaseButton.enabled = !mismatch && S(s[@"latestURL"]).length > 0;
    if (self.updateChecking || self.packageInstalling)
        [self.updateSpinner startAnimation:nil];
    else
        [self.updateSpinner stopAnimation:nil];
    NSTimeInterval stamp = [s[@"checkedAtEpoch"] doubleValue];
    NSString *when = stamp > 0 ? [NSDateFormatter localizedStringFromDate:[NSDate dateWithTimeIntervalSince1970:stamp]
                                                                dateStyle:NSDateFormatterMediumStyle
                                                                timeStyle:NSDateFormatterShortStyle]
                               : @"Not checked yet";
    DisplayValue(self.updateChecked, [@"Last check: " stringByAppendingString:when]);
    NSString *text = S(s[@"output"]).length ? S(s[@"output"]) : S(s[@"message"]);
    if (mismatch)
        text = @"The previous result applies to a different installation.";
    if (![self.updateText.string isEqual:text])
        self.updateText.string = text;
}

- (BOOL)dailyUpdatesEnabled {
    id value = self.prefs[@"checkNetatalkUpdates"];
    return [value isKindOfClass:[NSNumber class]] ? [value boolValue] : YES;
}

- (void)scheduledUpdateCheck:(id)sender {
    if (AFPSmokeReportPath || self.busy || self.updateChecking || ![self dailyUpdatesEnabled])
        return;
    NSTimeInterval last = MAX([self.packageStatus[@"checkedAtEpoch"] doubleValue], self.updateLastAttempt);
    if (last <= 0 || [[NSDate date] timeIntervalSince1970] - last >= 24 * 60 * 60)
        [self checkUpdates:nil];
}

- (void)checkUpdates:(id)sender {
    if (self.busy || self.updateChecking)
        return;
    self.updateChecking = YES;
    self.updateLastAttempt = [[NSDate date] timeIntervalSince1970];
    [self updatePackageDisplay];
    [self performSelectorInBackground:@selector(packageCheckThread:) withObject:[self.packageStatus copy] ?: @{}];
}

- (void)packageCheckThread:(NSDictionary *)cached {
    @autoreleasepool {
        NSDictionary *result;
        @try {
            result = PackageCheck();
        } @catch (NSException *error) {
            NSMutableDictionary *failed = [cached mutableCopy] ?: [NSMutableDictionary dictionary];
            failed[@"ok"] = @NO;
            failed[@"message"] = [error reason] ?: @"Update check failed.";
            failed[@"output"] = failed[@"message"];
            failed[@"checkedAtEpoch"] = @([[NSDate date] timeIntervalSince1970]);
            result = failed;
        }
        [self performSelectorOnMainThread:@selector(packageCheckDone:) withObject:result waitUntilDone:NO];
    }
}

- (void)packageCheckDone:(NSDictionary *)result {
    self.updateChecking = NO;
    self.packageStatus = result ?: @{};
    [self updatePackageDisplay];
    if (![result[@"ok"] boolValue])
        Log([@"Netatalk update check failed: " stringByAppendingString:S(result[@"message"])]);
}

- (void)toggleDailyUpdates:(id)sender {
    NSMutableDictionary *changed = [self.prefs mutableCopy];
    changed[@"checkNetatalkUpdates"] = @([sender state] == NSControlStateValueOn);
    @try {
        SavePrefs(changed);
        self.prefs = changed;
        [self updatePackageDisplay];
        if ([sender state] == NSControlStateValueOn)
            [self scheduledUpdateCheck:nil];
    } @catch (NSException *error) {
        Alert(@"Update-check preference was not saved", [error reason], @[ @"OK" ]);
        [self drawPage];
    }
}

- (void)installPackage:(id)sender {
    if (self.busy || self.updateChecking)
        return;
    NSDictionary *status = self.packageStatus;
    if (AFPStalePackageCheck(self.snapshot, status) || ![status[@"ok"] boolValue] ||
        ![status[@"canInstall"] boolValue]) {
        [self checkUpdates:nil];
        return;
    }
    if (![self.snapshot[@"processStatusKnown"] boolValue]) {
        Alert(@"Server status unavailable",
              @"Refresh server status in Overview before installing or updating Netatalk.", @[ @"OK" ]);
        return;
    }
    if ([self.snapshot[@"running"] boolValue]) {
        if (Alert(@"Stop Netatalk before updating",
                  @"Clients must be disconnected and the server stopped before package changes. Use Overview to stop "
                  @"the server when it is safe to interrupt connected clients.",
                  @[ @"Show Overview", @"Cancel" ]) == NSAlertFirstButtonReturn) {
            self.page = 0;
            [self drawPage];
        }
        return;
    }
    BOOL updating = [S(status[@"action"]) isEqualToString:@"update"];
    BOOL finishSetup = [S(status[@"action"]) isEqualToString:@"current"] && [status[@"installed"] boolValue] &&
                       [status[@"pamReady"] isKindOfClass:[NSNumber class]] && ![status[@"pamReady"] boolValue];
    NSString *body =
        finishSetup
            ? @"Netatalk is already current. Complete AFP account-authentication setup through the normal macOS "
              @"administrator dialog? Netatalk will not be reinstalled. Existing configuration and shared files are "
              @"preserved. The server stays stopped and no boot service is enabled."
            : [NSString
                  stringWithFormat:@"%@ Netatalk %@ using Homebrew? This can take several minutes. Existing afp.conf "
                                   @"and shared files are preserved. The daemon stays stopped and no boot service is "
                                   @"enabled. AFP authentication setup may request approval in the normal macOS "
                                   @"administrator dialog. Review the result before starting the server.",
                                   updating ? @"Update to" : @"Install", S(status[@"latestVersion"])];
    if (Alert(finishSetup ? @"Finish AFP setup?" : (updating ? @"Update Netatalk?" : @"Install Netatalk?"), body,
              @[ finishSetup ? @"Finish setup" : (updating ? @"Update" : @"Install"), @"Cancel" ]) !=
        NSAlertFirstButtonReturn)
        return;
    [self beginJob:@{@"kind" : @"packageInstall", @"setupOnly" : @(finishSetup)}];
}

- (void)openPackageRelease:(id)sender {
    NSString *address = S(self.packageStatus[@"latestURL"]);
    NSURL *url = [NSURL URLWithString:address];
    if ([[url scheme] isEqualToString:@"https"] && [[url host] isEqualToString:@"github.com"] &&
        [[url path] hasPrefix:@"/Netatalk/netatalk/releases/"])
        [[NSWorkspace sharedWorkspace] openURL:url];
}

- (NSString *)currentAddress {
    NSArray *addresses = AFPPreferredAddresses(self.snapshot);
    for (NSDictionary *item in addresses)
        if ([item[@"address"] isEqual:self.addressChoice])
            return AFPLocalURL(self.snapshot, item);
    return AFPLocalURL(self.snapshot, addresses.firstObject);
}

- (void)chooseAddress:(NSPopUpButton *)sender {
    self.addressChoice = sender.selectedItem.representedObject;
    [self.guide syncSnapshot:self.snapshot address:[self currentAddress]];
    [self updateAddress];
}

- (void)updateAddress {
    NSArray *addresses = AFPPreferredAddresses(self.snapshot);
    if (![addresses isEqual:self.addressesShown]) {
        self.addressesShown = addresses;
        [self.addressPopup removeAllItems];
        for (NSDictionary *item in addresses) {
            NSMenuItem *entry = [[NSMenuItem alloc]
                initWithTitle:[NSString stringWithFormat:@"%@   %@", item[@"interface"], item[@"address"]]
                       action:NULL
                keyEquivalent:@""];
            entry.representedObject = item[@"address"];
            [self.addressPopup.menu addItem:entry];
        }
        NSInteger selected = [self.addressPopup indexOfItemWithRepresentedObject:self.addressChoice];
        if (addresses.count)
            [self.addressPopup selectItemAtIndex:MAX(0, selected)];
        self.addressChoice = self.addressPopup.selectedItem.representedObject;
    }
    NSString *address = [self currentAddress];
    self.addressInterface.hidden = addresses.count != 1;
    self.addressPopup.hidden = addresses.count < 2;
    DisplayValue(self.addressInterface, S([addresses.firstObject objectForKey:@"interface"]));
    DisplayValue(self.addressText,
                 address.length ? address
                                : (self.snapshot.count ? @"No matching IPv4 address" : @"Finding local addresses…"));
    self.addressButton.enabled = address.length > 0;
    NSString *entry = AFPChooserAddress(address);
    DisplayValue(self.addressHelp,
                 entry.length ? [NSString stringWithFormat:@"In Chooser → AppleShare → Server IP Address…, enter %@.", entry]
                              : @"Check the network interface and the addresses in afp.conf.");
}

- (void)copyAddress:(id)sender {
    NSString *address = [self currentAddress];
    if (!address.length)
        return;
    NSPasteboard *board = NSPasteboard.generalPasteboard;
    [board clearContents];
    if ([board setString:address forType:NSPasteboardTypeString]) {
        self.addressButton.title = @"Copied";
        [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(restoreCopyTitle:) object:nil];
        [self performSelector:@selector(restoreCopyTitle:) withObject:nil afterDelay:1.6];
    }
}

- (void)restoreCopyTitle:(id)sender {
    self.addressButton.title = @"Copy AFP Address";
}

- (void)updateDisplay {
    NSDictionary *snapshot = self.snapshot;
    BOOL active = AFPForegroundServerActive();
    if (!active) {
        self.foregroundStartupVerified = NO;
        [self.folderHelperChecks removeAllObjects];
    }
    BOOL known = [snapshot[@"processStatusKnown"] boolValue], running = [snapshot[@"running"] boolValue],
         listening = [snapshot[@"listening"] boolValue];
    BOOL boot = [snapshot[@"boot"] boolValue], managed = active && self.foregroundStartupVerified;
    BOOL protected = [self sharesNeedAppFolderAccess:snapshot[@"shares"]];
    NSString *state =
        !snapshot.count
            ? @"Checking AFP…"
            : (listening ? @"AFP listening"
                         : (!known ? @"Status unavailable" : (running ? @"Listener unverified" : @"Server stopped")));
    if (self.guide.window.visible)
        [self.guide syncSnapshot:self.snapshot address:[self currentAddress]];
    self.window.subtitle = self.busy ? @"Working…" : (self.page == 0 ? @"AFP Server" : state);
    self.refreshItem.enabled = !self.busy && !self.editing;
    self.powerItem.title = running ? @"Stop Server…" : @"Start Server";
    self.powerItem.label = self.powerItem.title;
    self.powerItem.tag = running ? 2 : 1;
    self.powerItem.enabled = [self canRunServerAction:self.powerItem.tag];
    self.powerItem.toolTip = running ? @"Stop the server and disconnect clients" : @"Start Netatalk";
    if (@available(macOS 26.0, *))
        self.powerItem.style =
            !running && self.powerItem.enabled ? NSToolbarItemStyleProminent : NSToolbarItemStylePlain;
    self.statusItem.button.title = listening ? @"AFP On" : @"AFP";
    self.statusItem.button.toolTip = state;
    self.adminButton.enabled = !self.busy;
    if (self.addButton)
        self.addButton.enabled = !self.busy;
    [self populate:self.sharesTable
           records:snapshot[@"shares"]
             empty:snapshot.count ? @"No shares configured" : @"Reading configuration…"];
    if (self.page == 0) {
        NSString *host = S(snapshot[@"global"][@"server name"]);
        DisplayValue(self.hostTitle, host.length ? host : @"AFP Server");
        DisplayValue(self.hostState, managed ? [state stringByAppendingString:@" · Managed by this app"] : state);
        self.hostStateIcon.image =
            Symbol(listening ? @"checkmark.circle.fill"
                             : (running || !known ? @"exclamationmark.triangle.fill" : @"stop.circle.fill"),
                   nil);
        self.hostStateIcon.contentTintColor =
            listening ? NSColor.systemGreenColor
                      : (running || !known ? NSColor.systemOrangeColor : NSColor.secondaryLabelColor);
        NSString *version = AFPInstalledVersion(snapshot);
        NSString *package = version.length ? [@"Netatalk " stringByAppendingString:version] : S(snapshot[@"version"]);
        DisplayValue(self.hostVersion, package);
        [self updateAddress];
        NSString *instructions = protected ? @"For protected folders, leave AFP Server open. You can close the "
                                             @"window. Quitting stops the server."
                                           : @"Folder access also depends on the account used to sign in.";
        if (protected && running && !managed)
            instructions =
                @"Protected folders need access through this app. Check Shares before restarting the server.";
        DisplayValue(self.folderAccessNote, instructions);
        NSArray *warnings = snapshot[@"warnings"];
        DisplayValue(self.overviewWarnings, [warnings componentsJoinedByString:@"\n"]);
        self.overviewWarnings.hidden = warnings.count == 0;
        NSUInteger count = [snapshot[@"sessions"] count];
        NSString *clients = [snapshot[@"sessionsReadable"] boolValue]
                                ? [NSString stringWithFormat:@"%lu authenticated %@", (unsigned long)count,
                                                             count == 1 ? @"session" : @"sessions"]
                                : (known && !running ? @"Start the server to accept connections."
                                                     : @"Authenticated sessions unavailable");
        DisplayValue(self.sessionCount, clients);
        NSMutableArray *listeners = [NSMutableArray array];
        for (NSDictionary *socket in snapshot[@"sockets"])
            if ([socket[@"state"] isEqual:@"LISTEN"])
                [listeners addObject:S(socket[@"local"])];
        NSString *bootState = [snapshot[@"bootStatusKnown"] boolValue] ? (boot ? @"On" : @"Off") : @"Unknown";
        NSString *last = S(snapshot[@"timestamp"]);
        DisplayValue(
            self.listenerInfo,
            [NSString stringWithFormat:@"%@Boot startup: %@   ·   Login item: %@   ·   Updated %@",
                                       listeners.count
                                           ? [NSString stringWithFormat:@"Listening on %@\n",
                                                                        [listeners componentsJoinedByString:@", "]]
                                           : @"",
                                       bootState, ServiceStatus(SMAppService.mainAppService),
                                       last.length > 8 ? [last substringFromIndex:last.length - 8] : @"…"]);
    }
    if (self.page == 2) {
        NSDictionary *s = [self connectionSnapshot];
        BOOL old = s == self.adminSnapshot, readable = [s[@"sessionsReadable"] boolValue];
        NSString *note =
            old ? [NSString
                      stringWithFormat:@"Administrator snapshot from %@. Request a new snapshot for current data.",
                                       S(s[@"timestamp"])]
                : (known && !running ? @"The server is stopped. Start it to accept connections."
                                     : (readable ? @"Refreshed every five seconds."
                                                 : @"Session data is unavailable. Check statistics in Settings or "
                                                   @"request an administrator snapshot."));
        DisplayValue(self.connectionNote, note);
        [self populate:self.sessionsTable
               records:s[@"sessions"]
                 empty:readable ? @"No signed-in clients" : @"No session data"];
        [self populate:self.socketsTable records:s[@"sockets"] empty:@"No visible sockets"];
        if (![self.sessionRaw.string isEqual:S(s[@"sessionRaw"])])
            self.sessionRaw.string = S(s[@"sessionRaw"]);
    }
    [self populate:self.accountsTable
           records:self.users
             empty:self.busy ? @"Loading accounts…" : @"No accounts found"];
    BOOL locked = [self protectedConfigurationInUse];
    if (self.page == 1 || self.page == 5)
        self.lockHint.hidden = !locked;
    if (self.page == 5) {
        self.chooseConfigButton.enabled = !locked && !self.busy && snapshot.count > 0;
        for (NSControl *control in @[
                 self.saveSettingsButton, self.statsToggle, self.shellToggle, self.statsGroup, self.nameField,
                 self.uamField, self.portField
             ])
            control.enabled = !locked && !self.busy && snapshot.count > 0;
        self.serverBoot.enabled = !self.busy && (boot || !protected);
        self.autoMetadata.enabled =
            !self.busy && (self.selectedShare || self.autoMetadata.state == NSControlStateValueOn);
        self.appLogin.enabled = !self.busy;
        NSString *hint =
            protected ? @"Protected folders require a login session. Start the server from the app and leave it open."
                      : @"Opening the app at login leaves the server state unchanged.";
        DisplayValue(self.startupHint, [NSString stringWithFormat:@"%@ Login item: %@.", hint,
                                                                  ServiceStatus(SMAppService.mainAppService)]);
    }
    [self updateSelection];
    [self updatePackageDisplay];
}

- (void)refresh:(id)sender {
    if (self.busy || self.refreshing || self.editing)
        return;
    self.refreshing = YES;
    NSString *cfg = S(self.prefs[@"configPath"]);
    [self performSelectorInBackground:@selector(refreshThread:) withObject:cfg];
}

- (void)refreshThread:(NSString *)cfg {
    @autoreleasepool {
        NSDictionary *result;
        @try {
            result = Snapshot(cfg);
        } @catch (NSException *e) {
            result = @{@"warnings" : @[ [e reason] ], @"timestamp" : Stamp()};
        }
        NSMutableDictionary *reply = [result mutableCopy];
        reply[@"requestedConfig"] = S(cfg);
        [self performSelectorOnMainThread:@selector(refreshDone:) withObject:reply waitUntilDone:NO];
    }
}

- (void)refreshDone:(NSDictionary *)s {
    self.refreshing = NO;
    if (![S(s[@"requestedConfig"]) isEqual:S(self.prefs[@"configPath"])]) {
        [self refresh:nil];
        return;
    }
    if ([s[@"processStatusKnown"] boolValue] && ![s[@"running"] boolValue])
        self.adminSnapshot = nil;
    BOOL first = !self.snapshot.count;
    self.snapshot = s;
    if (first)
        self.rebuildAfterRefresh = YES;
    if (![S(self.prefs[@"selectedSection"]) length] && [s[@"shares"] count]) {
        self.prefs[@"selectedSection"] = s[@"shares"][0][@"section"];
        @try {
            SavePrefs(self.prefs);
        } @catch (NSException *e) {
            Log([e reason]);
        }
    }
    if (self.rebuildAfterRefresh && !self.editing) {
        self.rebuildAfterRefresh = NO;
        [self drawPage];
    }
    [self updateDisplay];
}

- (void)beginJob:(NSDictionary *)job {
    if (self.busy) {
        NSBeep();
        return;
    }
    self.busy = YES;
    self.packageInstalling = [S(job[@"kind"]) isEqualToString:@"packageInstall"];
    self.packageSetupOnly = self.packageInstalling && [job[@"setupOnly"] boolValue];
    [self updateDisplay];
    [self performSelectorInBackground:@selector(jobThread:) withObject:job];
}

- (void)jobThread:(NSDictionary *)job {
    @autoreleasepool {
        NSDictionary *result;
        @try {
            NSString *kind = S(job[@"kind"]);
            if ([kind isEqualToString:@"admin"])
                result = AdminCall(job[@"request"], job[@"secret"]);
            else if ([kind isEqualToString:@"packageInstall"])
                result = PackageInstallLatest();
            else if ([kind isEqualToString:@"users"])
                result = @{@"ok" : @YES, @"users" : Accounts(), @"silent" : @YES};
            else if ([kind isEqualToString:@"metadata"])
                result = MetadataRun(job[@"prefs"], [job[@"repair"] boolValue], NO);
            else if ([kind isEqualToString:@"test"])
                result = MetadataTest(job[@"prefs"]);
            else if ([kind isEqualToString:@"copy"])
                result = MetadataCopy(job[@"prefs"], job[@"source"], job[@"target"]);
            else if ([kind isEqualToString:@"diagnostics"]) {
                NSMutableString *out =
                    [NSMutableString stringWithFormat:@"AFP Server %@\n%@\n\n", AFP_VERSION, Stamp()];
                NSDictionary *i = Installation(S(job[@"prefs"][@"configPath"]));
                [out appendFormat:@"%@\n\n", JSON(i)];
                for (NSString *tool in
                     @[ @"netatalk", @"netatalkd", @"afpd", @"afpstats", @"nad", @"dbd", @"asip-status" ])
                    [out appendFormat:@"%@: %@\n", tool, Tool(tool) ?: @"not found"];
                [out appendFormat:@"\nSTATISTICS\n%@\nTCP SOCKETS (current user)\n%@\n",
                                  Run(@"afpstats", [NSArray array], 5, nil)[@"out"],
                                  Run(@"lsof", @[ @"-nP", @"-a", @"-c", @"afpd", @"-iTCP" ], 5, nil)[@"out"]];
                NSString *cfg = S(i[@"config"]);
                if ([cfg length]) {
                    AFPConfig *c = [[AFPConfig alloc] initWithText:ReadText(cfg)];
                    NSString *ext = S([c global][@"extmap file"]);
                    if (![ext length])
                        ext = [[cfg stringByDeletingLastPathComponent] stringByAppendingPathComponent:@"extmap.conf"];
                    if ([[NSFileManager defaultManager] isReadableFileAtPath:ext])
                        [out appendFormat:@"\nEXTENSION MAPPINGS (%@)\n%@\n", ext, ReadText(ext)];
                    NSString *log = S([c global][@"log file"]);
                    if ([log hasPrefix:@"/"])
                        [out appendFormat:@"\nSERVER LOG (last 80 lines)\n%@\n",
                                          Run(@"/usr/bin/tail", @[ @"-n", @"80", log ], 5, nil)[@"out"]];
                    NSArray *ports = [Match(@"^[0-9]+$", S([c global][@"afp port"])) count]
                                         ? @[ [c global][@"afp port"] ]
                                         : @[ @"548" ];
                    if (Tool(@"asip-status"))
                        [out appendFormat:@"\nAFP CAPABILITIES\n%@\n",
                                          Run(@"asip-status", @[ @"127.0.0.1", ports[0] ], 6, nil)[@"out"]];
                }
                result = @{@"ok" : @YES, @"message" : @"Diagnostics completed.", @"output" : out};
            } else if ([kind isEqualToString:@"oldAgent"]) {
                OldAgentsRemove();
                result =
                    @{@"ok" : @YES, @"message" : @"Old agent removed. Netatalk and shared files were not changed."};
            } else
                Fail(@"Unknown operation.");
        } @catch (NSException *e) {
            result = @{@"ok" : @NO, @"message" : [e reason] ?: @"Operation failed."};
        }
        NSMutableDictionary *reply = [result mutableCopy];
        reply[@"kind"] = job[@"kind"] ?: @"";
        if ([job[@"kind"] isEqualToString:@"admin"])
            reply[@"adminAction"] = S(job[@"request"][@"action"]);
        [self performSelectorOnMainThread:@selector(jobDone:) withObject:reply waitUntilDone:NO];
    }
}

- (void)jobDone:(NSDictionary *)r {
    if ([r[@"ok"] boolValue] && [r[@"foregroundServer"] boolValue]) {
        self.foregroundStartupVerified = YES;
        [self.folderHelperChecks removeAllObjects];
        for (id item in [r[@"folderChecks"] isKindOfClass:[NSArray class]] ? r[@"folderChecks"] : @[]) {
            if (![item isKindOfClass:[NSDictionary class]])
                continue;
            NSString *path = FolderAccessPath(S(item[@"path"]));
            if ([path length] && [item[@"ok"] boolValue] && [item[@"uid"] unsignedIntValue] == getuid())
                self.folderHelperChecks[path] = item;
        }
    }
    if ([r[@"ok"] boolValue] && [S(r[@"adminAction"]) isEqualToString:@"stop"]) {
        self.foregroundStartupVerified = NO;
        [self.folderHelperChecks removeAllObjects];
    }
    if ([S(r[@"kind"]) isEqualToString:@"packageInstall"]) {
        NSMutableDictionary *merged = [self.packageStatus mutableCopy] ?: [NSMutableDictionary dictionary];
        [merged addEntriesFromDictionary:r];
        self.packageStatus = merged;
        self.adminSnapshot = nil;
    }
    self.packageInstalling = NO;
    self.packageSetupOnly = NO;
    if ([S(r[@"kind"]) isEqualToString:@"admin"] && ![S(r[@"adminAction"]) isEqualToString:@"snapshot"])
        self.adminSnapshot = nil;
    self.busy = NO;
    if (r[@"users"])
        self.users = r[@"users"];
    if (r[@"snapshot"]) {
        self.adminSnapshot = r[@"snapshot"];
        self.snapshot = r[@"snapshot"];
    }
    if ([S(r[@"message"]) length])
        Log([NSString
            stringWithFormat:@"%@ %@\n%@", [r[@"ok"] boolValue] ? @"OK" : @"ERROR", r[@"message"], S(r[@"output"])]);
    if (self.metadataText && [@[ @"metadata", @"test", @"copy" ] containsObject:S(r[@"kind"])]) {
        [self.metadataText setString:JSON(r)];
    }
    if (self.activityText)
        [self.activityText setString:LogTail()];
    [self updateDisplay];
    if (![r[@"silent"] boolValue]) {
        NSString *body = S(r[@"output"]);
        if ([body length] > 1400)
            body = [[body substringToIndex:1400]
                stringByAppendingString:@"\n\nFull output is available in Activity & Diagnostics."];
        if (r[@"counts"])
            body = [NSString
                stringWithFormat:@"Share: %@\n\n%@\n\nBackup: %@", S(r[@"share"]), JSON(r[@"counts"]),
                                 [S(r[@"backup"]) length] ? r[@"backup"] : @"No changes required a backup."];
        if ([r[@"path"] length])
            body = [NSString stringWithFormat:@"%@\n\n%@", r[@"path"], body];
        Alert(S(r[@"message"]), body, @[ @"OK" ]);
    }
    if ([S(r[@"kind"]) isEqualToString:@"packageInstall"]) {
        self.rebuildAfterRefresh = YES;
        [self checkUpdates:nil];
    }
    if ([S(r[@"kind"]) isEqualToString:@"admin"]) {
        self.rebuildAfterRefresh = YES;
        if (self.page == 3) {
            [self beginJob:@{@"kind" : @"users"}];
        }
    }
    [self refresh:nil];
}

- (NSMutableDictionary *)request:(NSString *)action {
    NSMutableDictionary *request = [@{
        @"action" : action,
        @"config" : S(self.snapshot[@"config"]),
        @"section" : S(self.prefs[@"selectedSection"])
    } mutableCopy];
    NSArray *access = [self folderAccessTransferRecords];
    if ([access count])
        request[@"folderAccess"] = access;
    return request;
}

- (void)admin:(NSDictionary *)req secret:(NSString *)secret {
    NSMutableDictionary *j = [@{@"kind" : @"admin", @"request" : req} mutableCopy];
    if (secret)
        j[@"secret"] = secret;
    [self beginJob:j];
}

- (void)restoreFolderAccess {
    NSDictionary *saved = [self.prefs[@"folderAccessBookmarks"] isKindOfClass:[NSDictionary class]]
                              ? self.prefs[@"folderAccessBookmarks"]
                              : @{};
    for (NSString *path in saved) {
        NSDictionary *entry = [saved[path] isKindOfClass:[NSDictionary class]] ? saved[path] : @{};
        NSData *data = [[NSData alloc] initWithBase64EncodedString:S(entry[@"bookmark"]) options:0];
        if (!data)
            continue;
        BOOL stale = NO;
        NSError *error = nil;
        NSURL *url = [NSURL
            URLByResolvingBookmarkData:data
                               options:NSURLBookmarkResolutionWithSecurityScope | NSURLBookmarkResolutionWithoutUI
                         relativeToURL:nil
                   bookmarkDataIsStale:&stale
                                 error:&error];
        if (!url || stale || ![FolderAccessPath([url path]) isEqualToString:path])
            continue;
        if ([url startAccessingSecurityScopedResource])
            self.folderAccessURLs[path] = url;
    }
}

- (void)applicationWillTerminate:(NSNotification *)notification {
    for (NSURL *url in [self.folderAccessURLs allValues])
        [url stopAccessingSecurityScopedResource];
}

- (void)reviewFolderAccess:(id)sender {
    [self goToPage:1];
    [self updateDisplay];
    NSInteger row = AFPMatchingRow(11, sender, self.sharesTable.records);
    if (row >= 0) {
        [self.sharesTable selectRowIndexes:[NSIndexSet indexSetWithIndex:row] byExtendingSelection:NO];
        [self.sharesTable scrollRowToVisible:row];
    }
}

- (void)saveFolderAccessURL:(NSURL *)url forPath:(NSString *)path {
    if (![FolderAccessPath([url path]) isEqualToString:path])
        Fail(
            @"Choose the exact configured share folder. To use another folder, change the share through Edit first.");
    NSError *error = nil;
    NSData *bookmark = [url bookmarkDataWithOptions:NSURLBookmarkCreationWithSecurityScope
                     includingResourceValuesForKeys:nil
                                      relativeToURL:nil
                                              error:&error];
    if (!bookmark)
        Fail([@"Cannot retain the folder permission: " stringByAppendingString:S([error localizedDescription])]);
    NSData *transfer = [url bookmarkDataWithOptions:0
                     includingResourceValuesForKeys:nil
                                      relativeToURL:nil
                                              error:&error];
    if (!transfer)
        Fail([@"Cannot prepare the folder permission for the AFP launcher: "
            stringByAppendingString:S([error localizedDescription])]);
    BOOL scoped = [url startAccessingSecurityScopedResource];
    NSURL *previous = self.folderAccessURLs[path];
    if (scoped) {
        self.folderAccessURLs[path] = url;
        [previous stopAccessingSecurityScopedResource];
    }
    NSDictionary *check = ReadOnlyFolderAccess(path);
    self.folderAccessChecks[path] = check;
    if (![check[@"ok"] boolValue])
        Fail(S(check[@"error"]));
    NSMutableDictionary *saved = [self.prefs[@"folderAccessBookmarks"] isKindOfClass:[NSDictionary class]]
                                     ? [self.prefs[@"folderAccessBookmarks"] mutableCopy]
                                     : [NSMutableDictionary dictionary];
    saved[path] = @{
        @"bookmark" : [bookmark base64EncodedStringWithOptions:0],
        @"transferBookmark" : [transfer base64EncodedStringWithOptions:0],
        @"savedAt" : Stamp()
    };
    self.prefs[@"folderAccessBookmarks"] = saved;
    SavePrefs(self.prefs);
}

- (BOOL)chooseFolderAccessForShare:(NSDictionary *)share showReport:(BOOL)report {
    NSString *path = FolderAccessPath(S(share[@"path"]));
    BOOL wasEditing = self.editing;
    self.editing = YES;
    @try {
        NSOpenPanel *panel = [NSOpenPanel openPanel];
        [panel setCanChooseDirectories:YES];
        [panel setCanChooseFiles:NO];
        [panel setAllowsMultipleSelection:NO];
        [panel setCanCreateDirectories:NO];
        [panel setPrompt:@"Grant access"];
        [panel setMessage:[NSString stringWithFormat:
                                        @"Choose this share folder to allow AFP Server to access it:\n%@\n\nYour "
                                        @"folder stays in its current location. AFP access is checked separately.",
                                        path]];
        [panel setDirectoryURL:[NSURL fileURLWithPath:[path stringByDeletingLastPathComponent] isDirectory:YES]];
        [panel setNameFieldStringValue:[path lastPathComponent]];
        if ([panel runModal] != NSModalResponseOK)
            return NO;
        [self saveFolderAccessURL:[panel URL] forPath:path];
        [self.sharesTable reloadData];
        Log([NSString
            stringWithFormat:@"App folder access checked for %@. AFP access remains unverified.", S(share[@"name"])]);
        if (report)
            Alert(@"App folder access saved",
                  @"AFP Server can read this folder and its extended attributes. On Start or Restart, the helper "
                  @"checks access as your account. Read/write shares receive a new temporary test file that is "
                  @"removed afterward. Then reconnect your Classic Mac to check its volume list.",
                  @[ @"OK" ]);
        return YES;
    } @catch (NSException *exception) {
        Alert(@"Folder access not ready", [exception reason], @[ @"OK" ]);
        return NO;
    } @finally {
        self.editing = wasEditing;
        [self updateDisplay];
    }
}

- (void)grantFolderAccess:(id)sender {
    if (self.busy)
        return;
    NSDictionary *share = self.sharesTable ? [self selectedRow:self.sharesTable] : [self selectedShare];
    if (share)
        [self chooseFolderAccessForShare:share showReport:YES];
}

- (NSArray *)folderAccessTransferRecords {
    NSDictionary *saved = [self.prefs[@"folderAccessBookmarks"] isKindOfClass:[NSDictionary class]]
                              ? self.prefs[@"folderAccessBookmarks"]
                              : @{};
    NSMutableArray *records = [NSMutableArray array];
    for (NSDictionary *share in self.snapshot[@"shares"]) {
        NSString *path = FolderAccessPath(S(share[@"path"]));
        NSDictionary *entry = [saved[path] isKindOfClass:[NSDictionary class]] ? saved[path] : @{};
        NSString *bookmark = S(entry[@"transferBookmark"]);
        if ([bookmark length])
            [records addObject:@{@"path" : path, @"bookmark" : bookmark}];
    }
    return records;
}

- (BOOL)sharesNeedAppFolderAccess:(NSArray *)shares {
    for (NSDictionary *share in shares)
        if ([ProtectedFolderName(S(share[@"path"])) length])
            return YES;
    return NO;
}

- (BOOL)allowConfigurationOperation:(NSString *)operation candidateShares:(NSArray *)shares {
    BOOL protected =
        [self sharesNeedAppFolderAccess:self.snapshot[@"shares"]] || [self sharesNeedAppFolderAccess:shares];
    if (AFPForegroundServerActive() || ([self.snapshot[@"running"] boolValue] && protected)) {
        Alert(
            @"Stop the AFP server first",
            [NSString
                stringWithFormat:
                    @"%@ needs the protected-folder server to be stopped. Save files, disconnect clients and choose "
                    @"Stop in Overview. Return here to make the change, then start the server again from the app.",
                    operation],
            @[ @"Show Overview" ]);
        self.page = 0;
        [self drawPage];
        return NO;
    }
    return YES;
}

- (BOOL)prepareFolderAccessForServerAction {
    NSDictionary *saved = [self.prefs[@"folderAccessBookmarks"] isKindOfClass:[NSDictionary class]]
                              ? self.prefs[@"folderAccessBookmarks"]
                              : @{};
    for (NSDictionary *share in self.snapshot[@"shares"]) {
        NSString *path = FolderAccessPath(S(share[@"path"]));
        if (![ProtectedFolderName(path) length])
            continue;
        NSDictionary *entry = [saved[path] isKindOfClass:[NSDictionary class]] ? saved[path] : @{};
        if (![entry isKindOfClass:[NSDictionary class]] || ![S(entry[@"transferBookmark"]) length]) {
            Alert(@"Allow access to the protected share folder",
                  [NSString stringWithFormat:@"%@ is in your %@ folder. In Shares, choose Grant Folder Access before "
                                             @"starting the server. The folder will stay where it is.",
                                             S(share[@"name"]), ProtectedFolderName(path)],
                  @[ @"Show Shares" ]);
            [self reviewFolderAccess:share];
            return NO;
        }
        NSDictionary *check = ReadOnlyFolderAccess(path);
        self.folderAccessChecks[path] = check;
        if (![check[@"ok"] boolValue]) {
            Alert(@"Share folder access is blocked",
                  [NSString stringWithFormat:@"%@\n\n%@\n\nUse Shares → Grant Folder Access to review macOS "
                                             @"permission. The server was not changed.",
                                             S(share[@"name"]), S(check[@"error"])],
                  @[ @"Show Shares" ]);
            [self reviewFolderAccess:share];
            return NO;
        }
    }
    return YES;
}

- (void)serverAction:(id)sender {
    if (![self canRunServerAction:[sender tag]])
        return;
    NSInteger tag = [sender tag];
    NSString *action = tag == 1 ? @"start" : (tag == 2 ? @"stop" : @"restart");
    if (tag != 2 && ![self prepareFolderAccessForServerAction])
        return;
    if (tag != 1 && Alert(tag == 2 ? @"Stop AFP server?" : @"Restart AFP server?",
                          @"All connected AFP clients will be disconnected. Ongoing copies or writes may be "
                          @"interrupted. Save files and disconnect clients first.",
                          @[ @"Continue", @"Cancel" ]) != NSAlertFirstButtonReturn)
        return;
    [self admin:[self request:action] secret:nil];
}

- (void)adminRefresh:(id)s {
    [self admin:[self request:@"snapshot"] secret:nil];
}

- (NSDictionary *)selectedRow:(AFPList *)table {
    NSDictionary *entry = [self selectionIn:table];
    if (!entry)
        Alert(@"Select a row first", @"Choose the entry you want to manage.", @[ @"OK" ]);
    return entry;
}

- (void)useShare:(id)sender {
    NSDictionary *s = [self selectedRow:self.sharesTable];
    if (!s)
        return;
    @try {
        if ([self.prefs[@"automaticImport"] boolValue] &&
            ![S(self.prefs[@"selectedSection"]) isEqualToString:s[@"section"]]) {
            if (Alert(@"Switch the maintenance share?",
                      @"Automatic care will be disabled until you explicitly enable it for the new share. The old "
                      @"share and its files are not changed.",
                      @[ @"Switch share", @"Cancel" ]) != NSAlertFirstButtonReturn)
                return;
            self.prefs[@"automaticImport"] = @NO;
            [[SMAppService agentServiceWithPlistName:[AFP_AGENT stringByAppendingString:@".plist"]]
                unregisterAndReturnError:NULL];
        }
        self.prefs[@"selectedSection"] = s[@"section"];
        SavePrefs(self.prefs);
        [self updateDisplay];
    } @catch (NSException *e) {
        Alert(@"Share selection failed", [e reason], @[ @"OK" ]);
    }
}

- (void)openShare:(id)sender {
    NSDictionary *s = [self selectedRow:self.sharesTable] ?: [self selectedShare];
    if (s)
        [[NSWorkspace sharedWorkspace] openURL:[NSURL fileURLWithPath:s[@"path"]]];
}

- (void)chooseDialogFolder:(id)sender {
    NSOpenPanel *panel = [NSOpenPanel openPanel];
    [panel setCanChooseDirectories:YES];
    [panel setCanChooseFiles:NO];
    [panel setAllowsMultipleSelection:NO];
    [panel setCanCreateDirectories:YES];
    [panel setMessage:@"Choose the folder to export over AFP. Your files stay in this folder."];
    if ([[self.dialogPath stringValue] length])
        [panel setDirectoryURL:[NSURL fileURLWithPath:[self.dialogPath stringValue]]];
    if ([panel runModal] != NSModalResponseOK)
        return;
    NSURL *url = [panel URL];
    [self.dialogPath setStringValue:[url path]];
    if ([ProtectedFolderName([url path]) length]) {
        @try {
            [self saveFolderAccessURL:url forPath:FolderAccessPath([url path])];
        } @catch (NSException *exception) {
            Alert(@"Folder permission was not saved", [exception reason], @[ @"OK" ]);
        }
    }
}

- (void)addShare:(id)sender {
    [self editShareRecord:nil];
}

- (void)editShare:(id)sender {
    NSDictionary *s = [self selectedRow:self.sharesTable];
    if (s)
        [self editShareRecord:s];
}

- (void)editShareRecord:(NSDictionary *)share {
    if (self.busy || ![self allowConfigurationOperation:@"Editing shares" candidateShares:nil])
        return;
    self.editing = YES;
    @try {
        NSString *cfg = S(self.snapshot[@"config"]);
        if (![cfg length])
            Fail(@"Select an existing afp.conf in Settings first.");
        AFPConfig *c = [[AFPConfig alloc] initWithText:ReadText(cfg)];
        NSDictionary *opts = share[@"options"] ?: [NSDictionary dictionary];
        NSAlert *a = [NSAlert new];
        [a setMessageText:share ? @"Edit AFP share" : @"Add AFP share"];
        [a setInformativeText:@"The folder path is written to afp.conf. Files are not moved. Access is also limited "
                              @"by macOS filesystem permissions."];
        [a addButtonWithTitle:@"Review changes"];
        [a addButtonWithTitle:@"Cancel"];
        AFPFlippedView *v = [[AFPFlippedView alloc] initWithFrame:NSMakeRect(0, 0, 620, 325)];
        Label(v, @"Config section", NSMakeRect(0, 6, 125, 23), 12, NO);
        NSTextField *section = Field(v, share ? share[@"section"] : @"Classic", NSMakeRect(140, 2, 475, 26), NO);
        [section setEditable:!share];
        Label(v, @"AFP volume name", NSMakeRect(0, 43, 130, 23), 12, NO);
        NSTextField *name = Field(v, share ? share[@"name"] : @"Classic Files", NSMakeRect(140, 39, 475, 26), NO);
        Label(v, @"Shared folder", NSMakeRect(0, 80, 125, 23), 12, NO);
        self.dialogPath = Field(v, share ? share[@"path"] : @"", NSMakeRect(140, 76, 365, 26), NO);
        Button(v, @"Choose...", NSMakeRect(512, 73, 106, 32), self, @selector(chooseDialogFolder:));
        Label(v, @"Allowed users", NSMakeRect(0, 117, 125, 23), 12, NO);
        NSTextField *users = Field(v, S(opts[@"valid users"]), NSMakeRect(140, 113, 475, 26), NO);
        [users setPlaceholderString:@"alice afp_user @group (blank: server default)"];
        Label(v, @"Allowed networks", NSMakeRect(0, 154, 130, 23), 12, NO);
        NSTextField *hosts = Field(v, S(opts[@"hosts allow"]), NSMakeRect(140, 150, 475, 26), NO);
        [hosts setPlaceholderString:@"Optional, e.g. 192.0.2.0/24"];
        NSButton *ro =
            Check(v, @"Read-only share", NSMakeRect(140, 190, 450, 24), YesValue(opts[@"read only"]), nil, NULL);
        NSButton *classic =
            Check(v, @"Apply native Mac metadata options (Netatalk 4.1 or newer)", NSMakeRect(140, 224, 470, 24),
                  [S(opts[@"ea"]) isEqualToString:@"sys"] || !share, nil, NULL);
        Note(v,
             @"Leave unchecked to preserve current storage options. Changing an AppleDouble backend does not "
             @"recreate lost data. Back up your archive first; inspect and restore metadata separately.",
             NSMakeRect(0, 270, 620, 50));
        [a setAccessoryView:v];
        if ([a runModal] != NSAlertFirstButtonReturn)
            return;
        NSString *sec = Trim([section stringValue]), *path = SafeRoot(Trim([self.dialogPath stringValue]));
        NSString *volume = Trim([name stringValue]);
        if (![volume length] || [volume containsString:@":"] || [volume containsString:@"\n"])
            Fail(@"The AFP volume name is empty or invalid.");
        if (!share && [c section:sec])
            Fail(@"That config section already exists.");
        NSMutableDictionary *o = [@{
            @"path" : path,
            @"volume name" : volume,
            @"read only" : [ro state] == NSControlStateValueOn ? @"yes" : @"no",
            @"valid users" : Trim([users stringValue]),
            @"hosts allow" : Trim([hosts stringValue])
        } mutableCopy];
        if ([classic state] == NSControlStateValueOn) {
            NSArray *ver = Match(@"(?:Netatalk|netatalk)[^0-9]*(\\d+)\\.(\\d+)", S(self.snapshot[@"version"]));
            if (!ver || [ver[1] intValue] < 4 || ([ver[1] intValue] == 4 && [ver[2] intValue] < 1))
                Fail(@"Native macOS FinderInfo integration requires Netatalk 4.1 or newer. The installed version was "
                     @"not verified as compatible.");
            o[@"ea"] = @"sys";
            o[@"mac charset"] = @"MAC_ROMAN";
            o[@"convert appledouble"] = @"yes";
        }
        [c patchSection:sec options:o create:!share];
        [c validate];
        NSDictionary *savedAccess = [self.prefs[@"folderAccessBookmarks"] isKindOfClass:[NSDictionary class]]
                                        ? self.prefs[@"folderAccessBookmarks"]
                                        : @{};
        NSDictionary *accessEntry = [savedAccess[FolderAccessPath(path)] isKindOfClass:[NSDictionary class]]
                                        ? savedAccess[FolderAccessPath(path)]
                                        : @{};
        if ([ProtectedFolderName(path) length] && ![S(accessEntry[@"transferBookmark"]) length]) {
            if (Alert(@"Allow access to this share folder",
                      [NSString stringWithFormat:@"%@ is protected by macOS. Choose this folder in the next dialog "
                                                 @"to keep sharing it from its current location.",
                                                 ProtectedFolderName(path)],
                      @[ @"Choose folder", @"Cancel" ]) != NSAlertFirstButtonReturn)
                return;
            if (![self chooseFolderAccessForShare:@{@"path" : path, @"name" : volume} showReport:NO])
                return;
        }
        [self previewConfig:c path:cfg];
    } @catch (NSException *e) {
        Alert(@"Share not changed", [e reason], @[ @"OK" ]);
    } @finally {
        self.dialogPath = nil;
        self.editing = NO;
    }
}

- (void)previewConfig:(AFPConfig *)c path:(NSString *)path {
    if (![self allowConfigurationOperation:@"Changing the configuration" candidateShares:[c shares]])
        return;
    NSAlert *a = [NSAlert new];
    [a setMessageText:@"Apply this configuration?"];
    [a setInformativeText:
            ([self sharesNeedAppFolderAccess:self.snapshot[@"shares"]] || [self sharesNeedAppFolderAccess:[c shares]])
                ? @"A backup is created before writing. The server stays stopped after this change. Start it again "
                  @"from Overview to use the saved folder permissions."
                : @"A backup is created before writing. A running server is restarted, disconnecting clients. Failed "
                  @"restart verification triggers a rollback. A stopped server stays stopped."];
    [a addButtonWithTitle:@"Apply"];
    [a addButtonWithTitle:@"Cancel"];
    AFPFlippedView *v = [[AFPFlippedView alloc] initWithFrame:NSMakeRect(0, 0, 680, 300)];
    TextBox(v, NSMakeRect(0, 0, 680, 300), [c text]);
    [a setAccessoryView:v];
    if ([a runModal] != NSAlertFirstButtonReturn)
        return;
    NSMutableDictionary *r = [self request:@"applyConfig"];
    r[@"config"] = path;
    r[@"expected"] = c.original;
    r[@"text"] = [c text];
    NSMutableArray *access = [NSMutableArray array];
    NSDictionary *saved = [self.prefs[@"folderAccessBookmarks"] isKindOfClass:[NSDictionary class]]
                              ? self.prefs[@"folderAccessBookmarks"]
                              : @{};
    for (NSDictionary *share in [c shares]) {
        NSString *path = FolderAccessPath(S(share[@"path"]));
        NSDictionary *entry = [saved[path] isKindOfClass:[NSDictionary class]] ? saved[path] : @{};
        if ([S(entry[@"transferBookmark"]) length])
            [access addObject:@{@"path" : path, @"bookmark" : entry[@"transferBookmark"]}];
    }
    r[@"folderAccess"] = access;
    [self admin:r secret:nil];
}

- (void)removeShare:(id)sender {
    if (![self allowConfigurationOperation:@"Removing a share" candidateShares:nil])
        return;
    NSDictionary *s = [self selectedRow:self.sharesTable];
    if (!s || self.busy)
        return;
    if (Alert(
            @"Remove this AFP share?",
            [NSString stringWithFormat:@"Remove [%@] from afp.conf? Its folder and all files stay on disk. Connected "
                                       @"clients will be disconnected if the running server is restarted.",
                                       s[@"section"]],
            @[ @"Review removal", @"Cancel" ]) != NSAlertFirstButtonReturn)
        return;
    @try {
        NSString *p = S(self.snapshot[@"config"]);
        AFPConfig *c = [[AFPConfig alloc] initWithText:ReadText(p)];
        [c removeSection:s[@"section"]];
        [self previewConfig:c path:p];
    } @catch (NSException *e) {
        Alert(@"Share not removed", [e reason], @[ @"OK" ]);
    }
}

- (void)disconnect:(id)sender {
    NSDictionary *s = [self selectedRow:self.socketsTable];
    if (!s)
        return;
    if (![s[@"state"] isEqualToString:@"ESTABLISHED"]) {
        Alert(@"Choose an established connection", @"Listening sockets cannot be disconnected as client sessions.",
              @[ @"OK" ]);
        return;
    }
    if (Alert(@"Disconnect this AFP client?",
              [NSString stringWithFormat:@"%@ -> %@\nPID %@. Ongoing file writes may be interrupted. The process is "
                                         @"rechecked before the signal is sent.",
                                         s[@"local"], s[@"remote"], s[@"pid"]],
              @[ @"Disconnect", @"Cancel" ]) != NSAlertFirstButtonReturn)
        return;
    NSMutableDictionary *r = [self request:@"disconnect"];
    r[@"pid"] = s[@"pid"];
    r[@"local"] = s[@"local"];
    r[@"remote"] = s[@"remote"];
    [self admin:r secret:nil];
}

- (void)addAccount:(id)sender {
    [self accountDialog:nil];
}

- (void)changePassword:(id)sender {
    NSDictionary *u = [self selectedRow:self.accountsTable];
    if (!u)
        return;
    if (![u[@"managed"] boolValue]) {
        Alert(@"Existing account",
              @"Personal macOS account passwords are not changed here. Use System Settings for that account.",
              @[ @"OK" ]);
        return;
    }
    [self accountDialog:u];
}

- (void)accountDialog:(NSDictionary *)user {
    if (self.busy)
        return;
    self.editing = YES;
    @try {
        NSAlert *a = [NSAlert new];
        [a setMessageText:user ? @"Change sharing-account password" : @"Create sharing account"];
        [a setInformativeText:
                @"New accounts are local, hidden, and non-administrator, with no interactive login shell. The "
                @"password is transferred to the helper through an in-memory pipe, not command arguments or a file."];
        [a addButtonWithTitle:user ? @"Change password" : @"Create account"];
        [a addButtonWithTitle:@"Cancel"];
        AFPFlippedView *v = [[AFPFlippedView alloc] initWithFrame:NSMakeRect(0, 0, 540, 185)];
        Label(v, @"Account name", NSMakeRect(0, 6, 150, 23), 12, NO);
        NSTextField *name = Field(v, user ? user[@"name"] : @"afp_mac", NSMakeRect(165, 2, 370, 26), NO);
        [name setEditable:!user];
        Label(v, @"Display name", NSMakeRect(0, 47, 150, 23), 12, NO);
        NSTextField *display = Field(v, user ? user[@"display"] : @"Classic Mac", NSMakeRect(165, 43, 370, 26), NO);
        [display setEditable:!user];
        Label(v, @"New password", NSMakeRect(0, 88, 150, 23), 12, NO);
        NSTextField *pw = Field(v, @"", NSMakeRect(165, 84, 370, 26), YES);
        Label(v, @"Repeat password", NSMakeRect(0, 129, 150, 23), 12, NO);
        NSTextField *again = Field(v, @"", NSMakeRect(165, 125, 370, 26), YES);
        [a setAccessoryView:v];
        if ([a runModal] != NSAlertFirstButtonReturn)
            return;
        NSString *password = [pw stringValue];
        if (![password isEqualToString:[again stringValue]])
            Fail(@"Passwords do not match.");
        if ([password lengthOfBytesUsingEncoding:NSUTF8StringEncoding] < 8)
            Fail(@"Use a password of at least 8 bytes. For very old clients, check their password/UAM limits.");
        NSMutableDictionary *r = [self request:user ? @"resetPassword" : @"createUser"];
        r[@"user"] = Trim([name stringValue]);
        r[@"display"] = Trim([display stringValue]);
        [pw setStringValue:@""];
        [again setStringValue:@""];
        [self admin:r secret:password];
    } @catch (NSException *e) {
        Alert(@"Account not changed", [e reason], @[ @"OK" ]);
    } @finally {
        self.editing = NO;
    }
}

- (void)deleteAccount:(id)sender {
    NSDictionary *u = [self selectedRow:self.accountsTable];
    if (!u)
        return;
    if (![u[@"managed"] boolValue]) {
        Alert(@"Existing account protected", @"Only sharing accounts created by this app can be deleted here.",
              @[ @"OK" ]);
        return;
    }
    if (Alert(@"Remove sharing account?",
              [NSString stringWithFormat:@"Remove %@ from macOS? No shared files are deleted. Existing ACLs or "
                                         @"allowlists referring to the account are not automatically rewritten.",
                                         u[@"name"]],
              @[ @"Remove account", @"Cancel" ]) != NSAlertFirstButtonReturn)
        return;
    NSMutableDictionary *r = [self request:@"deleteUser"];
    r[@"user"] = u[@"name"];
    [self admin:r secret:nil];
}

- (void)grantACL:(id)sender {
    NSDictionary *u = [self selectedRow:self.accountsTable], *s = [self selectedShare];
    if (!u)
        return;
    if (!s) {
        Alert(@"Choose a share first", @"Choose a share in Shares and click Set as Target.", @[ @"OK" ]);
        return;
    }
    NSInteger answer = Alert(
        @"Grant folder access?",
        [NSString
            stringWithFormat:@"Account: %@\nFolder: %@\n\nAdd inheritable permissions on this folder only. Existing "
                             @"files are not rewritten recursively. Read-only ACLs do not remove permissions the "
                             @"user already has. Also configure AFP Allowed users / Read only separately.",
                             u[@"name"], s[@"path"]],
        @[ @"Read / write", @"Read only", @"Cancel" ]);
    if (answer != 1000 && answer != 1001)
        return;
    NSMutableDictionary *r = [self request:@"grantACL"];
    r[@"user"] = u[@"name"];
    r[@"readOnly"] = @(answer == 1001);
    [self admin:r secret:nil];
}

- (void)inspectMetadata:(id)s {
    [self beginJob:@{@"kind" : @"metadata", @"prefs" : [self.prefs copy], @"repair" : @NO}];
}

- (void)repairMetadata:(id)s {
    if (Alert(@"Restore missing Classic metadata?",
              @"Only the selected share is touched. Sources are backed up and retained. Existing native metadata is "
              @"never replaced. Restoration pauses when AFP clients are connected or their status is unknown. This "
              @"cannot recreate resource-fork data that no longer exists.",
              @[ @"Restore missing metadata", @"Cancel" ]) != 1000)
        return;
    [self beginJob:@{@"kind" : @"metadata", @"prefs" : [self.prefs copy], @"repair" : @YES}];
}

- (void)testMetadata:(id)s {
    if (self.busy)
        return;
    NSDictionary *share = [self selectedShare];
    if (!share) {
        Alert(@"Choose a share first", @"Choose a share in Shares and click Set as Target.", @[ @"OK" ]);
        return;
    }
    if (Alert(@"Create a Classic Mac test file?",
              [NSString stringWithFormat:@"Create a new uniquely named file in %@ with a resource fork, Type TEXT "
                                         @"and Creator ttxt? Existing files remain unchanged. The new file remains "
                                         @"available for testing from your Classic Mac.",
                                         share[@"path"]],
              @[ @"Create test file", @"Cancel" ]) != NSAlertFirstButtonReturn)
        return;
    [self beginJob:@{@"kind" : @"test", @"prefs" : [self.prefs copy]}];
}

- (void)importFiles:(id)s {
    if (self.busy)
        return;
    NSInteger kind = Alert(@"Import into the AFP share",
                           @"Requires Netatalk's nad 4.6 or newer to preserve Mac metadata and coordinate CNID "
                           @"records. Existing destinations are not overwritten. Source symlinks and nested mounted "
                           @"volumes are rejected; copying is verified before the final item is published.",
                           @[ @"Choose file", @"Choose folder", @"Cancel" ]);
    if (kind != 1000 && kind != 1001)
        return;
    NSString *source = Choose(kind == 1001, @"Choose the source to copy", nil);
    if (!source)
        return;
    NSDictionary *share = [self selectedShare];
    if (!share)
        return;
    NSString *dest = Choose(YES, @"Choose a destination inside the selected AFP share", share[@"path"]);
    if (!dest)
        return;
    if (Alert(@"Import this item?",
              [NSString stringWithFormat:@"Copy %@ into %@? The destination must be inside the selected share. An "
                                         @"existing destination with the same name is rejected.",
                                         source, dest],
              @[ @"Import", @"Cancel" ]) != NSAlertFirstButtonReturn)
        return;
    [self beginJob:@{@"kind" : @"copy", @"prefs" : [self.prefs copy], @"source" : source, @"target" : dest}];
}

- (void)checkCNID:(id)s {
    [self cnid:NO];
}

- (void)repairCNID:(id)s {
    [self cnid:YES];
}

- (void)cnid:(BOOL)repair {
    if (![self allowConfigurationOperation:@"CNID maintenance" candidateShares:nil])
        return;
    BOOL protected = [self sharesNeedAppFolderAccess:self.snapshot[@"shares"]];
    NSString *body =
        protected
            ? (repair ? @"A recognised database backup is required. Only the selected share is reconciled, without a "
                        @"forced database wipe. The server stays stopped afterward; start it again from Overview."
                      : @"Run an offline check of the selected CNID database. No CNID records are intentionally "
                        @"changed. The server stays stopped afterward; start it again from Overview.")
            : (repair ? @"Netatalk will be stopped and clients disconnected. A recognised database location must be "
                        @"backed up first. Only the selected share is reconciled; no forced -f rebuild. The previous "
                        @"running state is restored afterward."
                      : @"Netatalk will be stopped for this read-only check, disconnecting clients, then restarted "
                        @"if it was running. No CNID records are intentionally changed.");
    if (Alert(repair ? @"Reconcile CNID database?" : @"Check CNID database?", body, @[ @"Continue", @"Cancel" ]) !=
        NSAlertFirstButtonReturn)
        return;
    NSMutableDictionary *r = [self request:@"cnid"];
    r[@"repair"] = @(repair);
    [self admin:r secret:nil];
}

- (void)chooseConfig:(id)s {
    if (self.busy || [self protectedConfigurationInUse])
        return;
    self.editing = YES;
    NSString *p = nil;
    @try {
        p = Choose(NO, @"Select the existing Netatalk afp.conf",
                   [S(self.snapshot[@"config"]) stringByDeletingLastPathComponent]);
    } @finally {
        self.editing = NO;
    }
    if (!p || [p isEqual:self.snapshot[@"config"]])
        return;
    if (![[p lastPathComponent] isEqualToString:@"afp.conf"]) {
        Alert(@"Select afp.conf", @"The server's real configuration file is required.", @[ @"OK" ]);
        return;
    }
    @try {
        self.adminSnapshot = nil;
        self.prefs[@"configPath"] = p;
        self.prefs[@"selectedSection"] = @"";
        self.prefs[@"automaticImport"] = @NO;
        SavePrefs(self.prefs);
        [[SMAppService agentServiceWithPlistName:[AFP_AGENT stringByAppendingString:@".plist"]]
            unregisterAndReturnError:NULL];
        self.rebuildAfterRefresh = YES;
        [self refresh:nil];
    } @catch (NSException *e) {
        Alert(@"Could not change config selection", [e reason], @[ @"OK" ]);
    }
}

- (void)applySettings:(id)s {
    if (self.busy)
        return;
    self.editing = YES;
    @try {
        NSString *p = S(self.snapshot[@"config"]);
        AFPConfig *c = [[AFPConfig alloc] initWithText:ReadText(p)];
        NSString *uam = Trim([self.uamField stringValue]);
        BOOL weak = [uam containsString:@"clrtxt"] || [uam containsString:@"guest"] ||
                    [uam containsString:@"uams_dhx.so"] || [uam containsString:@"randnum"];
        if (weak && Alert(@"Legacy authentication selected",
                          @"Guest or legacy authentication weakens protection; clear-text passwords can be observed "
                          @"on the network. Use only on an isolated/trusted LAN. These methods may require "
                          @"separately installed modules or password stores.",
                          @[ @"Use these methods", @"Cancel" ]) != 1000)
            return;
        NSString *group = Trim([self.statsGroup stringValue]);
        if ([self.statsToggle state] == NSControlStateValueOn && !Match(@"^[A-Za-z0-9_.-]+$", group))
            Fail(@"Enter a valid existing statistics group name, such as admin.");
        NSMutableDictionary *o = [@{
            @"server name" : Trim([self.nameField stringValue]),
            @"afp port" : Trim([self.portField stringValue]),
            @"afpstats" : [self.statsToggle state] == NSControlStateValueOn ? @"yes" : @"no",
            @"afpstats group" : group,
            @"valid shellcheck" : [self.shellToggle state] == NSControlStateValueOn ? @"no" : @"yes",
            @"uam list" : uam
        } mutableCopy];
        if (![uam length])
            Fail(@"At least one login method is required.");
        [c patchSection:@"Global" options:o create:YES];
        [c validate];
        [self previewConfig:c path:p];
    } @catch (NSException *e) {
        Alert(@"Settings not applied", [e reason], @[ @"OK" ]);
    } @finally {
        self.editing = NO;
    }
}

- (BOOL)stableAppLocation {
    NSString *b = [BundleRoot() stringByStandardizingPath];
    NSString *userApps =
        [[NSHomeDirectory() stringByAppendingPathComponent:@"Applications"] stringByAppendingString:@"/"];
    if ([b containsString:@"AppTranslocation"] || (![b hasPrefix:@"/Applications/"] && ![b hasPrefix:userApps])) {
        Alert(@"Move the app to Applications first",
              @"Quit the app, move AFP Server.app to /Applications or ~/Applications, reopen it, then enable startup "
              @"services. You can use the app normally from Downloads.",
              @[ @"OK" ]);
        return NO;
    }
    return YES;
}

- (void)toggleLogin:(id)sender {
    if (self.busy || ([sender state] == NSControlStateValueOn && ![self stableAppLocation])) {
        [self drawPage];
        return;
    }
    NSError *e = nil;
    SMAppService *s = [SMAppService mainAppService];
    BOOL on = [sender state] == NSControlStateValueOn;
    BOOL ok = on ? [s registerAndReturnError:&e] : [s unregisterAndReturnError:&e];
    if (!ok)
        Alert(@"Login item could not be changed", S([e localizedDescription]), @[ @"OK" ]);
    else if ([s status] == 2)
        Alert(@"Approval required", @"Enable AFP Server in System Settings > General > Login Items & Extensions.",
              @[ @"OK" ]);
    Log([NSString stringWithFormat:@"App login item: %@", ServiceStatus(s)]);
    [self drawPage];
}

- (void)toggleBoot:(id)sender {
    if (self.busy) {
        [self drawPage];
        return;
    }
    BOOL on = [sender state] == NSControlStateValueOn;
    if (!on && ![self allowConfigurationOperation:@"Changing boot startup" candidateShares:nil]) {
        [sender setState:NSControlStateValueOn];
        return;
    }
    if (on) {
        for (NSDictionary *share in self.snapshot[@"shares"]) {
            if ([ProtectedFolderName(S(share[@"path"])) length]) {
                [sender setState:NSControlStateValueOff];
                Alert(@"Protected shares need your login session",
                      @"These shares use macOS folder consent and require AFP Server to stay open after login. "
                      @"Enable Open AFP Server when I log in, then start the server from the app. Boot startup "
                      @"before login cannot provide this access.",
                      @[ @"OK" ]);
                return;
            }
        }
    }
    if (Alert(on ? @"Start Netatalk at system boot?" : @"Disable Netatalk boot startup?",
              on ? @"The existing Netatalk LaunchDaemon will be registered/enabled and the server started. A running "
                   @"server may restart and disconnect clients. This runs independently of the app and may run "
                   @"before login."
                 : @"The boot registration will be disabled. A running Homebrew server is restarted as a one-time "
                   @"service, which briefly disconnects clients.",
              @[ @"Apply", @"Cancel" ]) != 1000) {
        [sender setState:!on];
        return;
    }
    NSMutableDictionary *r = [self request:@"boot"];
    r[@"enabled"] = @(on);
    [self admin:r secret:nil];
}

- (void)toggleMetadata:(id)sender {
    BOOL on = [sender state] == NSControlStateValueOn;
    @try {
        if (self.busy || (on && ![self stableAppLocation])) {
            [self drawPage];
            return;
        }
        SMAppService *svc = [SMAppService agentServiceWithPlistName:[AFP_AGENT stringByAppendingString:@".plist"]];
        NSError *e = nil;
        if (on) {
            NSDictionary *s = [self selectedShare];
            if (!s)
                Fail(@"Choose an existing share first.");
            NSString *root = SafeRoot(s[@"path"]);
            NSDictionary *a = [[NSFileManager defaultManager] attributesOfItemAtPath:root error:NULL];
            if (Alert(
                    @"Enable automatic metadata care?",
                    [NSString
                        stringWithFormat:
                            @"Only %@ is maintained. Every 60 seconds the native worker checks for stable "
                            @"AppleDouble files. It pauses while AFP users are connected or session status is "
                            @"unavailable. Sources are backed up and retained. Existing metadata is not overwritten.",
                            root],
                    @[ @"Enable", @"Cancel" ]) != 1000) {
                [self drawPage];
                return;
            }
            self.prefs[@"maintenanceIdentity"] =
                [NSString stringWithFormat:@"%@:%@:%@", root, S(a[NSFileSystemNumber]), S(a[NSFileSystemFileNumber])];
            self.prefs[@"automaticImport"] = @YES;
            SavePrefs(self.prefs);
            if (![svc registerAndReturnError:&e]) {
                self.prefs[@"automaticImport"] = @NO;
                SavePrefs(self.prefs);
                Fail(S([e localizedDescription]));
            }
            if ([svc status] == 2)
                Alert(@"Background item needs approval",
                      @"Approve AFP Server in System Settings > General > Login Items & Extensions. Care is not "
                      @"active until approved.",
                      @[ @"OK" ]);
        } else {
            self.prefs[@"automaticImport"] = @NO;
            SavePrefs(self.prefs);
            if (![svc unregisterAndReturnError:&e] && [svc status] != 0)
                Fail(S([e localizedDescription]));
        }
        Log([NSString stringWithFormat:@"Metadata care: %@", ServiceStatus(svc)]);
        [self drawPage];
    } @catch (NSException *e) {
        Alert(@"Metadata service not changed", [e reason], @[ @"OK" ]);
        [self drawPage];
    }
}

- (void)openLoginSettings:(id)s {
    [SMAppService openSystemSettingsLoginItems];
}

- (void)workerStatus:(id)s {
    NSDictionary *last = JSONFile([SupportDir() stringByAppendingPathComponent:@"metadata-worker-status.json"]);
    NSString *service = [NSString stringWithFormat:@"gui/%d/%@", getuid(), AFP_AGENT];
    NSDictionary *r = Run(@"/bin/launchctl", @[ @"print", service ], 4, nil);
    NSString *state = @"Not loaded";
    if ([r[@"ok"] boolValue]) {
        NSArray *m = Match(@"state = ([^\\r\\n]+)", r[@"out"]);
        state = m ? Trim(m[1]) : @"Loaded";
    }
    NSString *details = [NSString
        stringWithFormat:@"Registration: %@\nlaunchd: %@\n\nA timer-based agent normally exits between checks; "
                         @"loaded does not mean a process is currently running.\n\nLast result:\n%@",
                         ServiceStatus(
                             [SMAppService agentServiceWithPlistName:[AFP_AGENT stringByAppendingString:@".plist"]]),
                         state, last ? JSON(last) : @"No worker run recorded yet."];
    Alert(@"Metadata worker status", details, @[ @"OK" ]);
}

- (void)removeOldAgent:(id)s {
    if (Alert(@"Remove the old script agent?",
              @"Only the known v1-v6 metadata agent and its dot_clean worker scripts are removed. This does not "
              @"remove Netatalk, the new worker, shared files, or afp.conf.",
              @[ @"Remove old agent", @"Cancel" ]) == 1000)
        [self beginJob:@{@"kind" : @"oldAgent"}];
}

- (void)uninstallApp:(id)sender {
    if (self.busy || self.editing) {
        NSBeep();
        return;
    }
    if (AFPForegroundServerActive()) {
        Alert(@"Stop the server before removing the app",
              @"The app currently keeps a protected-folder AFP server running. Save files, disconnect clients and "
              @"choose Stop in Overview before uninstalling AFP Server.",
              @[ @"OK" ]);
        return;
    }
    NSString *bundle = BundleRoot();
    if (![bundle hasSuffix:@".app"]) {
        Alert(@"Cannot locate the app", @"The current application bundle could not be located.", @[ @"OK" ]);
        return;
    }
    NSString *body = [NSString
        stringWithFormat:@"Move this copy to the Trash?\n%@\n\nThe app's login item and metadata worker will be "
                         @"unregistered first. Netatalk, its startup daemon, sharing accounts, afp.conf and shared "
                         @"files are preserved. Logs, backups and preferences remain in your Library.",
                         bundle];
    if (Alert(@"Uninstall AFP Server?", body, @[ @"Move app to Trash", @"Cancel" ]) != NSAlertFirstButtonReturn)
        return;
    @try {
        NSMutableDictionary *prefs = [self.prefs mutableCopy];
        prefs[@"automaticImport"] = @NO;
        SavePrefs(prefs);
        self.prefs = prefs;
        for (SMAppService *service in @[
                 [SMAppService agentServiceWithPlistName:[AFP_AGENT stringByAppendingString:@".plist"]],
                 [SMAppService mainAppService]
             ]) {
            NSInteger state = ServiceState(service);
            if (state == SMAppServiceStatusNotRegistered || state == SMAppServiceStatusNotFound)
                continue;
            NSError *error = nil;
            if (![service unregisterAndReturnError:&error])
                Fail([NSString stringWithFormat:
                                   @"The app was retained because its startup registration could not be removed. %@",
                                   S([error localizedDescription])]);
        }
        self.busy = YES;
        [self.timer invalidate];
        self.timer = nil;
        [self.updateTimer invalidate];
        self.updateTimer = nil;
        [self updateDisplay];
        [[NSWorkspace sharedWorkspace]
                  recycleURLs:@[ [NSURL fileURLWithPath:bundle] ]
            completionHandler:^(NSDictionary<NSURL *, NSURL *> *moved, NSError *error) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    if (error) {
                        self.busy = NO;
                        Alert(@"App could not be moved to Trash", S([error localizedDescription]), @[ @"OK" ]);
                        [self beginMonitoring:nil];
                        [self drawPage];
                    } else {
                        self.busy = NO;
                        [[NSApplication sharedApplication] terminate:nil];
                    }
                });
            }];
    } @catch (NSException *e) {
        Alert(@"App was retained", [e reason], @[ @"OK" ]);
        [self drawPage];
    }
}

- (void)refreshLog:(id)s {
    [self.activityText setString:LogTail()];
    [self.activityText scrollRangeToVisible:NSMakeRange(self.activityText.string.length, 0)];
}

- (void)openLogs:(id)s {
    [[NSWorkspace sharedWorkspace] openURL:[NSURL fileURLWithPath:SupportDir()]];
}

- (void)showConfig:(id)s {
    NSString *p = S(self.snapshot[@"config"]);
    if ([p length])
        [[NSWorkspace sharedWorkspace] activateFileViewerSelectingURLs:@[ [NSURL fileURLWithPath:p] ]];
}

- (void)diagnostics:(id)s {
    [self beginJob:@{@"kind" : @"diagnostics", @"prefs" : [self.prefs copy]}];
}

@end

int AFPAppMain(void) {
    NSApplication *app = [AFPApplication sharedApplication];
    [app setActivationPolicy:AFPSmokeReportPath &&
                                     ![NSProcessInfo.processInfo.environment[@"AFP_TEST_WINDOW"] boolValue]
                                 ? NSApplicationActivationPolicyAccessory
                                 : NSApplicationActivationPolicyRegular];
    __attribute__((objc_precise_lifetime)) AFPController *controller = [AFPController new];
    [app setDelegate:controller];
    [app run];
    (void)controller;
    return 0;
}
