#pragma once
#import "Interface.h"
#import "GuideArtwork.h"

enum { AFPGuideCount = 6 };

static NSArray<NSString *> *AFPGuideTitles(BOOL german) {
    return german ? @[ @"Chooser öffnen", @"AppleShare wählen", @"Adresse eingeben", @"Anmelden",
                       @"Freigaben auswählen", @"Laufwerke öffnen" ]
                  : @[ @"Open Chooser", @"Choose AppleShare", @"Enter the address", @"Sign in",
                       @"Select your shares", @"Open the disks" ];
}

// Read-only annotations over a 640 × 480 illustration. No event targets, mock
// password controls, network calls or saved login data belong in this view.
@interface AFPGuidePicture : NSView
@property (nonatomic, strong) NSImage *diagram;
@property (nonatomic, assign) NSInteger step;
@property (nonatomic, copy) NSString *entry;
@end

@implementation AFPGuidePicture
- (BOOL)isFlipped { return YES; }

- (void)mark:(NSRect)rect {
    NSBezierPath *path = [NSBezierPath bezierPathWithRoundedRect:rect xRadius:5 yRadius:5];
    [[NSColor colorWithWhite:0 alpha:0.87] setStroke];
    path.lineWidth = 5;
    [path stroke];
    [[NSColor colorWithSRGBRed:1 green:0.72 blue:0.08 alpha:1] setStroke];
    path.lineWidth = 3;
    [path stroke];
}

- (void)drawRect:(NSRect)dirty {
    if (!self.diagram)
        return;
    [NSGraphicsContext saveGraphicsState];
    NSAffineTransform *transform = [NSAffineTransform transform];
    [transform scaleBy:NSWidth(self.bounds) / 640.0];
    [transform concat];
    NSRect frame = NSMakeRect(0, 0, 640, 480);
    [[NSBezierPath bezierPathWithRoundedRect:frame xRadius:8 yRadius:8] addClip];
    NSGraphicsContext.currentContext.imageInterpolation = NSImageInterpolationNone;
    [self.diagram drawInRect:frame fromRect:NSZeroRect operation:NSCompositingOperationSourceOver
                    fraction:1 respectFlipped:YES hints:nil];
    switch (self.step) {
    case 0:
        [self mark:NSMakeRect(5, 3, 59, 20)];
        [self mark:NSMakeRect(7, 111, 202, 23)];
        break;
    case 1:
        [self mark:NSMakeRect(114, 88, 70, 55)];
        [self mark:NSMakeRect(328, 288, 154, 28)];
        break;
    case 2:
        if (self.entry.length)
            [self.entry drawAtPoint:NSMakePoint(158, 171) withAttributes:@{
                NSFontAttributeName : [NSFont monospacedDigitSystemFontOfSize:13 weight:NSFontWeightSemibold],
                NSForegroundColorAttributeName : NSColor.blackColor
            }];
        [self mark:NSMakeRect(146, 164, 346, 32)];
        if (self.entry.length)
            [self mark:NSMakeRect(411, 251, 82, 34)];
        break;
    case 3:
        [self mark:NSMakeRect(178, 185, 308, 81)];
        [self mark:NSMakeRect(420, 294, 83, 34)];
        break;
    case 4:
        [self mark:NSMakeRect(180, 146, 226, 41)];
        [self mark:NSMakeRect(428, 297, 72, 33)];
        break;
    case 5:
        [self mark:NSMakeRect(425, 86, 199, 59)];
        break;
    }
    [NSGraphicsContext restoreGraphicsState];
}
@end

@interface AFPConnectionGuide : NSObject
@property (nonatomic, strong) NSWindow *window;
@property (nonatomic, strong) AFPGuidePicture *picture;
@property (nonatomic, strong) NSTextField *counter, *heading, *instruction, *detail, *note;
@property (nonatomic, strong) NSPopUpButton *jump, *language;
@property (nonatomic, strong) NSButton *back, *next;
@property (nonatomic, strong) NSArray<NSImage *> *images;
@property (nonatomic, assign) NSInteger step;
@property (nonatomic, assign) BOOL german;
@property (nonatomic, copy) NSString *entry, *host, *shareNames;
@property (nonatomic, copy) NSString *status;
@property (nonatomic, readonly) BOOL hasIllustrations;
- (void)showForSnapshot:(NSDictionary *)snapshot address:(NSString *)url;
- (void)syncSnapshot:(NSDictionary *)snapshot address:(NSString *)url;
- (void)render;
@end

@implementation AFPConnectionGuide
- (BOOL)hasIllustrations { return self.images.count == AFPGuideCount; }

- (instancetype)init {
    if (!(self = [super init]))
        return nil;
    NSMutableArray *images = [NSMutableArray array];
    for (NSInteger step = 0; step < AFPGuideCount; step++)
        [images addObject:AFPGuideDiagram(step)];
    self.images = images;
    self.german = [NSLocale.preferredLanguages.firstObject hasPrefix:@"de"];
    CGFloat width = self.hasIllustrations ? 1004 : 640;
    NSSize screen = NSScreen.mainScreen.visibleFrame.size;
    self.window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0,0,MIN(width,screen.width - 24),MIN(580,screen.height - 65))
        styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskResizable |
                  NSWindowStyleMaskMiniaturizable backing:NSBackingStoreBuffered defer:NO];
    self.window.releasedWhenClosed = NO;
    self.window.contentMinSize = NSMakeSize(self.hasIllustrations ? 780 : 610, 470);
    self.window.contentMaxSize = NSMakeSize(self.hasIllustrations ? 1700 : 680, 1150);
    self.window.tabbingMode = NSWindowTabbingModeDisallowed;
    self.window.title = @"Connect from Mac OS 9";
    NSView *body = self.window.contentView;
    self.picture = [AFPGuidePicture new];
    self.picture.translatesAutoresizingMaskIntoConstraints = NO;
    self.picture.hidden = !self.hasIllustrations;
    [self.picture setAccessibilityElement:self.hasIllustrations];
    [self.picture setAccessibilityRole:NSAccessibilityImageRole];
    [body addSubview:self.picture];

    self.counter = Type(@"", 13, NSFontWeightMedium);
    self.counter.textColor = NSColor.secondaryLabelColor;
    self.heading = Caption(@"");
    self.heading.font = [NSFont systemFontOfSize:23 weight:NSFontWeightBold];
    self.instruction = Caption(@"");
    self.instruction.font = [NSFont systemFontOfSize:15];
    self.detail = Caption(@"");
    self.detail.font = [NSFont systemFontOfSize:15 weight:NSFontWeightSemibold];
    self.detail.maximumNumberOfLines = 3;
    self.detail.lineBreakMode = NSLineBreakByTruncatingTail;
    self.note = Caption(@"");
    self.heading.textColor = self.instruction.textColor = self.detail.textColor = NSColor.labelColor;
    NSStackView *copy = Stack(YES, 15, @[self.counter, self.heading, self.instruction, self.detail, self.note]);
    [copy setCustomSpacing:6 afterView:self.counter];
    [body addSubview:copy];
    for (NSView *field in copy.arrangedSubviews)
        [field.widthAnchor constraintEqualToAnchor:copy.widthAnchor].active = YES;
    self.jump = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    [self.jump setContentCompressionResistancePriority:NSLayoutPriorityRequired
                                       forOrientation:NSLayoutConstraintOrientationHorizontal];
    self.jump.target = self;
    self.jump.action = @selector(jumpToStep:);
    self.language = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    [self.language addItemsWithTitles:@[ @"English", @"Deutsch" ]];
    self.language.target = self;
    self.language.action = @selector(switchLanguage:);
    [self.language selectItemAtIndex:self.german ? 1 : 0];
    self.back = Action(@"Back", self, @selector(previous:));
    self.next = Action(@"Next", self, @selector(advance:));
    self.next.keyEquivalent = @"\r";
    [self.next.widthAnchor constraintGreaterThanOrEqualToConstant:94].active = YES;
    NSStackView *nav = Row(@[self.jump, self.language, Space(), self.back, self.next]);
    [body addSubview:nav];
    NSBox *line = Rule();
    line.translatesAutoresizingMaskIntoConstraints = NO;
    [body addSubview:line];
    [NSLayoutConstraint activateConstraints:@[
        [nav.leadingAnchor constraintEqualToAnchor:body.leadingAnchor constant:20],
        [nav.trailingAnchor constraintEqualToAnchor:body.trailingAnchor constant:-20],
        [nav.bottomAnchor constraintEqualToAnchor:body.bottomAnchor constant:-18],
        [line.leadingAnchor constraintEqualToAnchor:body.leadingAnchor],
        [line.trailingAnchor constraintEqualToAnchor:body.trailingAnchor],
        [line.bottomAnchor constraintEqualToAnchor:nav.topAnchor constant:-16],
        [copy.trailingAnchor constraintEqualToAnchor:body.trailingAnchor constant:-24],
        [copy.topAnchor constraintGreaterThanOrEqualToAnchor:body.topAnchor constant:10],
        [copy.bottomAnchor constraintLessThanOrEqualToAnchor:line.topAnchor constant:-10],
        [copy.centerYAnchor constraintEqualToAnchor:self.picture.centerYAnchor],
        [self.picture.leadingAnchor constraintEqualToAnchor:body.leadingAnchor constant:20],
        [self.picture.heightAnchor constraintEqualToAnchor:self.picture.widthAnchor multiplier:0.75],
        [self.picture.topAnchor constraintGreaterThanOrEqualToAnchor:body.topAnchor constant:12],
        [self.picture.bottomAnchor constraintLessThanOrEqualToAnchor:line.topAnchor constant:-12],
        [copy.leadingAnchor constraintEqualToAnchor:self.picture.trailingAnchor constant:self.hasIllustrations ? 24 : 4],
        [copy.widthAnchor constraintGreaterThanOrEqualToConstant:287]
    ]];
    NSLayoutConstraint *center = [self.picture.centerYAnchor constraintEqualToAnchor:body.centerYAnchor constant:-30];
    center.priority = 800;
    center.active = YES;
    if (self.hasIllustrations) {
        NSLayoutConstraint *target = [copy.widthAnchor constraintEqualToConstant:296];
        target.priority = 790;
        target.active = YES;
    } else {
        PinWidth(self.picture, 0);
        [body.widthAnchor constraintGreaterThanOrEqualToConstant:610].active = YES;
    }
    [self.window center];
    return self;
}

- (void)showForSnapshot:(NSDictionary *)snapshot address:(NSString *)url {
    if (!self.window.visible)
        self.step = 0;
    [self syncSnapshot:snapshot address:url];
    [self.window makeKeyAndOrderFront:nil];
}

- (void)syncSnapshot:(NSDictionary *)snapshot address:(NSString *)url {
    NSString *entry = AFPChooserAddress(url);
    NSString *host = Trim(snapshot[@"global"][@"server name"]);
    NSString *names = AFPGuideShareNames(snapshot[@"shares"]);
    NSString *status = [snapshot[@"listening"] boolValue] ? @"listening" :
                  ![snapshot[@"processStatusKnown"] boolValue] ? @"unknown" :
                  [snapshot[@"running"] boolValue] ? @"unverified" : @"stopped";
    if (self.window.visible && [entry isEqual:self.entry] && [host isEqual:self.host] &&
        [names isEqual:self.shareNames] && [status isEqual:self.status])
        return;
    self.entry = entry;
    self.host = host;
    self.shareNames = names;
    self.status = status;
    [self render];
}

- (void)switchLanguage:(id)sender {
    self.german = self.language.indexOfSelectedItem == 1;
    [self render];
}

- (void)jumpToStep:(id)sender {
    self.step = self.jump.indexOfSelectedItem;
    [self render];
}

- (void)advance:(id)sender {
    if (self.step + 1 == AFPGuideCount)
        [self.window performClose:nil];
    else {
        self.step++;
        [self render];
    }
}

- (void)previous:(id)sender {
    self.step = MAX(0, self.step - 1);
    [self render];
}

- (void)render {
    BOOL de = self.german;
    NSArray *titles = AFPGuideTitles(de);
    if (![self.jump.itemTitles isEqual:titles]) {
        [self.jump removeAllItems];
        [self.jump addItemsWithTitles:titles];
    }
    [self.jump selectItemAtIndex:self.step];
    self.window.title = de ? @"Mit Mac OS 9 verbinden" : @"Connect from Mac OS 9";
    self.window.subtitle = self.hasIllustrations ? (de ? @"Illustrationen  ·  AppleShare 3.9.2" : @"Illustrations  ·  AppleShare 3.9.2") : @"AppleShare";
    self.language.accessibilityLabel = de ? @"Sprache der Anleitung" : @"Guide language";
    self.jump.accessibilityLabel = de ? @"Schritt auswählen" : @"Choose a step";
    self.back.enabled = self.step > 0;
    self.back.title = de ? @"Zurück" : @"Back";
    self.next.title = self.step == AFPGuideCount - 1 ? (de ? @"Fertig" : @"Done") : (de ? @"Weiter" : @"Next");
    DisplayValue(self.counter, [NSString stringWithFormat:de ? @"Schritt %ld von %d" : @"Step %ld of %d",
                                  (long)self.step + 1, AFPGuideCount]);
    DisplayValue(self.heading, titles[self.step]);
    NSString *instruction = @"", *detail = @"", *note = @"";
    switch (self.step) {
    case 0:
        instruction = de ? @"Klicke auf dem alten Mac auf den Schreibtisch. Klicke oben links auf das Apple-Logo und wähle „Chooser“."
                         : @"Click the desktop on the old Mac. Click the Apple logo in the top-left corner and choose Chooser.";
        detail = de ? @"Apple-Menü → Chooser" : @"Apple menu → Chooser";
        if ([self.status isEqual:@"stopped"])
            note = de ? @"Der Server ist aus. Klicke auf diesem Mac vor dem Verbinden auf „Start Server“. Beide Macs müssen sich über das Netzwerk erreichen können."
                      : @"The server is stopped. Click Start Server on this Mac before connecting. Both Macs must be able to reach each other over the network.";
        else if (![self.status isEqual:@"listening"])
            note = de ? @"Prüfe in „Overview“, ob der Server Verbindungen annimmt. Die Adresse allein bestätigt das noch nicht."
                      : @"Check Overview to see if the server is accepting connections. An address alone does not confirm this.";
        else
            note = de ? @"Dieser Mac nimmt AFP-Verbindungen an. Beide Macs sollten im selben lokalen Netzwerk sein."
                      : @"This Mac is listening for AFP connections. Keep both Macs on the same local network.";
        break;
    case 1:
        instruction = de ? @"Klicke links auf „AppleShare“. Klicke dann rechts unter der Serverliste auf „Server IP Address…“."
                         : @"Click AppleShare on the left. Click “Server IP Address…” below the server list on the right.";
        detail = de ? @"Die Serverliste darf leer sein." : @"The server list can be empty.";
        note = de ? @"Die Verbindung läuft über TCP/IP. Du brauchst hier keinen Server aus der Liste auszuwählen."
                  : @"You are connecting over TCP/IP. You can enter the address without choosing a server from the list.";
        break;
    case 2:
        instruction = de ? @"Gib auf dem alten Mac bei „Enter the Server Address“ genau diese Adresse ein. Klicke auf „Connect“."
                         : @"On the old Mac, type this exact value in Enter the Server Address. Click Connect.";
        detail = self.entry;
        note = de ? @"Lass „afp://“ weg. Port 548 ist voreingestellt. Einen abweichenden Port zeigt die App direkt hinter der IP an."
                  : @"Leave out afp://. AppleShare assumes port 548. If this Mac uses another port, it’s included above.";
        if ([self.status isEqual:@"stopped"])
            note = de ? @"Der Server ist aus. Klicke auf diesem Mac zuerst auf „Start Server“. Gib die Adresse ohne „afp://“ ein."
                      : @"The server is stopped. Click Start Server on this Mac first. Enter the address without afp://.";
        if (!self.entry.length) {
            instruction = de ? @"Es gibt gerade keine passende IPv4-Adresse. Prüfe auf diesem Mac das Netzwerk und die Auswahl in „Overview“."
                             : @"No matching IPv4 address is available. Check this Mac’s network and the interface in Overview.";
            note = de ? @"Warte mit „Connect“, bis die Adresse hier erscheint." : @"Wait for an address here before clicking Connect.";
        }
        break;
    case 3:
        instruction = de ? @"Wähle „Registered User“. Trage bei „Name“ den Kurznamen des Benutzerkontos und bei „Password“ das zugehörige Passwort ein. Klicke auf „Connect“."
                         : @"Choose Registered User. Enter the sharing account’s short name in Name and its password in Password. Click Connect.";
        if (self.host.length)
            detail = [NSString stringWithFormat:de ? @"Dein Server heißt „%@“." : @"Your server is “%@”.", self.host];
        note = de ? @"Gib das Passwort nur auf dem alten Mac ein. „Studio Mac“ ist ein Beispiel. Deine Konten stehen hier unter „Accounts“."
                  : @"Enter credentials only on the old Mac. “Studio Mac” is an example. Check Accounts on this Mac for account names.";
        if (!self.hasIllustrations)
            note = de ? @"Gib das Passwort nur auf dem alten Mac ein. Deine Konten stehen hier unter „Accounts“."
                      : @"Enter credentials only on the old Mac. Check Accounts on this Mac for account names.";
        break;
    case 4:
        instruction = de ? @"Klicke auf den Namen der Freigabe. Für zwei benachbarte Freigaben halte die Umschalttaste gedrückt und klicke auf den zweiten Namen. Bestätige mit „OK“."
                         : @"Click the share name. To mount two adjacent shares, hold Shift and click the second name. Click OK.";
        detail = self.shareNames.length ? self.shareNames : (de ? @"Prüfe „Shares“ auf diesem Mac." : @"Check Shares on this Mac.");
        note = de ? @"Die Kästchen rechts sind für den nächsten Systemstart. Das Bild zeigt Beispiele. Welche Ordner du siehst, hängt vom Konto ab."
                  : @"The boxes on the right are for startup. The picture uses example names. Your account determines which shares appear.";
        if (!self.hasIllustrations)
            note = de ? @"Die Kästchen rechts sind für den nächsten Systemstart. Sichtbare Ordner hängen vom Konto ab."
                      : @"The boxes on the right are for startup. Your account determines which shares appear.";
        break;
    case 5:
        instruction = de ? @"Schließe „Chooser“ über das kleine Quadrat links oben. Auf dem Schreibtisch erscheint für jede verbundene Freigabe ein Laufwerk. Öffne es per Doppelklick."
                         : @"Close Chooser with the small square in its top-left corner. Each mounted share appears as a disk on the desktop. Double-click one to open it.";
        detail = de ? @"Zum Trennen das Laufwerk auswerfen." : @"Eject the disk to disconnect.";
        note = de ? @"Fehlt ein Ordner? Prüfe unter „Shares“ den Zugriff auf dem modernen Mac und die Rechte des Kontos. Verbinde dich danach neu."
                  : @"Missing a folder? Check the app’s folder access in Shares and the account’s permissions on this Mac, then reconnect.";
        break;
    }
    DisplayValue(self.instruction, instruction);
    DisplayValue(self.detail, detail);
    self.detail.hidden = !detail.length;
    DisplayValue(self.note, note);
    if (self.hasIllustrations) {
        self.picture.diagram = self.images[self.step];
        self.picture.step = self.step;
        self.picture.entry = self.entry;
        self.picture.accessibilityLabel = [NSString stringWithFormat:@"Mac OS 9 — %@", titles[self.step]];
        self.picture.needsDisplay = YES;
    }
}
@end
