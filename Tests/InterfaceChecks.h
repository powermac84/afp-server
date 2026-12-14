// Included inside AFPController. Run only after layout settles in --ui-smoke-test.
// Diagnostics may be saved to disk. Never include a field value, title or tooltip.
- (void)interfaceFailure:(NSString *)reason {
    Fail([NSString
        stringWithFormat:@"Page %ld (%@): %@", (long)self.page, NSStringFromSize(self.content.bounds.size), reason]);
}

- (void)checkInterfaceTarget:(id)target action:(SEL)action {
    // A nil target is normal for responder-chain actions.
    if (action && target && ![target respondsToSelector:action])
        [self interfaceFailure:[@"Unresolved action " stringByAppendingString:NSStringFromSelector(action)]];
}

- (void)collectInterfaceControls:(NSView *)container into:(NSMutableArray<NSView *> *)controls {
    for (NSView *view in container.subviews) {
        if (view.isHidden || view.alphaValue <= 0)
            continue;
        // A table or log is one viewport. Its internal clips, row views, field
        // editors, scrollers and header controls are laid out by AppKit.
        if ([view isKindOfClass:NSScrollView.class]) {
            NSView *doc = [(NSScrollView *)view documentView];
            if ([doc isKindOfClass:NSTableView.class]) {
                NSTableView *table = (NSTableView *)doc;
                [self checkInterfaceTarget:table.target action:table.doubleAction];
            }
            [controls addObject:view];
        } else if ([view isKindOfClass:NSControl.class]) {
            NSControl *control = (NSControl *)view;
            [self checkInterfaceTarget:control.target action:control.action];
            if ([control isKindOfClass:NSTextField.class]) {
                NSTextField *field = (NSTextField *)control;
                if (!field.isEditable && !field.isBezeled && !field.stringValue.length)
                    continue;
            } else if ([control isKindOfClass:NSImageView.class] && !control.action)
                continue;
            [controls addObject:view];
        } else {
            [self collectInterfaceControls:view into:controls];
        }
    }
}

- (NSRect)interfaceFrame:(NSView *)view {
    // Alignment rects exclude the focus halo and shadow of native controls.
    NSRect rect = [view alignmentRectForFrame:view.frame];
    rect = [self.content convertRect:rect fromView:view.superview];
    NSString *name = NSStringFromClass(view.class);
    if (NSIsEmptyRect(rect))
        [self interfaceFailure:[name stringByAppendingString:@" has no usable area"]];
    for (NSView *parent = view.superview; parent; parent = parent.superview) {
        if (parent == self.content || parent.clipsToBounds) {
            NSRect limit = [self.content convertRect:parent.bounds fromView:parent];
            if (!NSContainsRect(NSInsetRect(limit, -2, -2), rect))
                [self interfaceFailure:[NSString stringWithFormat:@"%@ %@ clipped by %@", name,
                                                                  NSStringFromRect(rect), NSStringFromRect(limit)]];
        }
        if (parent == self.content)
            break; // Content below the fold is reachable by scrolling.
    }
    if ([view isKindOfClass:NSButton.class] && ![view isKindOfClass:NSPopUpButton.class]) {
        NSButton *button = (NSButton *)view;
        if (button.imagePosition != NSImageOnly && button.title.length) {
            NSFont *font = button.font ?: [NSFont systemFontOfSize:NSFont.systemFontSize];
            NSSize title = [button.title sizeWithAttributes:@{NSFontAttributeName : font}];
            if (title.width > NSWidth(view.bounds) + 2 || title.height > NSHeight(view.bounds) + 2)
                [self interfaceFailure:[NSString stringWithFormat:@"Button %@ title cannot fit %@",
                                                                  button.action ? NSStringFromSelector(button.action)
                                                                                : name,
                                                                  NSStringFromRect(rect)]];
        }
    } else if ([view isKindOfClass:NSTextField.class]) {
        NSTextField *field = (NSTextField *)view;
        if (!field.isEditable && !field.isBezeled) {
            // Respect intentional single-line ellipses (for example file paths).
            NSSize fit = [field sizeThatFits:NSMakeSize(NSWidth(field.bounds), CGFLOAT_MAX)];
            if (fit.height > NSHeight(field.bounds) + 3)
                [self interfaceFailure:[NSString stringWithFormat:@"%@ %@ needs %.0f pt of height", name,
                                                                  NSStringFromRect(rect), fit.height]];
            // A short label may share a full-width row with a trailing action.
            CGFloat width = MIN(NSWidth(rect), field.intrinsicContentSize.width);
            if (width > 0) {
                if (field.alignment == NSTextAlignmentRight)
                    rect.origin.x += NSWidth(rect) - width;
                if (field.alignment == NSTextAlignmentCenter)
                    rect.origin.x += (NSWidth(rect) - width) / 2;
                rect.size.width = width;
            }
        }
    }
    return rect;
}

- (void)validateInterfaceLayout:(NSView *)root {
    if (![self.content isDescendantOf:root] || self.content.isHiddenOrHasHiddenAncestor ||
        NSIsEmptyRect(self.content.visibleRect))
        [self interfaceFailure:@"The current page has no visible document"];
    for (NSToolbarItem *item in self.window.toolbar.items)
        [self checkInterfaceTarget:item.target action:item.action];
    NSMutableArray<NSView *> *controls = [NSMutableArray array];
    [self collectInterfaceControls:self.content into:controls];
    if (!controls.count)
        [self interfaceFailure:@"No page controls were rendered"];
    NSMutableArray<NSValue *> *frames = [NSMutableArray array];
    for (NSView *control in controls) {
        NSRect rect = [self interfaceFrame:control];
        for (NSUInteger i = 0; i < frames.count; i++) {
            NSRect other = frames[i].rectValue;
            NSRect overlap = NSIntersectionRect(rect, other);
            if (NSWidth(overlap) > 3 && NSHeight(overlap) > 3)
                [self interfaceFailure:[NSString stringWithFormat:@"%@ %@ overlaps %@ %@",
                                                                  NSStringFromClass(control.class),
                                                                  NSStringFromRect(rect),
                                                                  NSStringFromClass(controls[i].class),
                                                                  NSStringFromRect(other)]];
        }
        [frames addObject:[NSValue valueWithRect:rect]];
    }
}

// Use synthetic snapshots only. No actions, permissions, clipboard or saved
// settings are touched while changing data beneath the AppKit views.
- (void)validateInterfaceTransitions {
    if (!AFPSmokeReportPath)
        return;
    NSDictionary *first = @{@"name" : @"Disk A", @"section" : @"A", @"path" : @"/Users/fixture/Downloads/Alpha"};
    NSDictionary *second = @{
        @"name" : @"Classic Project Files",
        @"section" : @"B",
        @"path" : @"/Users/fixture/Downloads/Studio/Files/Classic"
    };
    NSDictionary *a = @{@"interface" : @"en0", @"address" : @"192.0.2.1"};
    NSDictionary *b = @{@"interface" : @"en1", @"address" : @"192.0.2.2"};
    NSDictionary *socket =
        @{@"pid" : @"100", @"state" : @"ESTABLISHED", @"local" : @"192.0.2.2:548", @"remote" : @"192.0.2.3:1234"};
    NSMutableDictionary *sample = [@{
        @"shares" : @[ first, second ],
        @"addresses" : @[ a, b ],
        @"processStatusKnown" : @YES,
        @"running" : @NO,
        @"config" : @"/etc/afp.conf",
        @"binary" : @"/test/netatalk",
        @"version" : @"netatalk 4.6.2",
        @"global" : @{@"afp port" : @"548"}
    } mutableCopy];
    NSDictionary *before = self.snapshot, *package = self.packageStatus;
    NSMutableDictionary *prefs = self.prefs;
    self.prefs = [@{@"selectedSection" : @"A"} mutableCopy];
    self.snapshot = sample;
    self.addressChoice = nil;
    [self goToPage:0];
    if (self.addressPopup.numberOfItems != 2 || !self.powerItem.enabled || self.powerItem.tag != 1)
        Fail(@"Stopped server controls are incorrect.");
    [self.addressPopup selectItemAtIndex:1];
    [self chooseAddress:self.addressPopup];
    [self reviewFolderAccess:second];
    if (self.sharesTable.selectedRow != 1 || ![self.targetLabel.stringValue isEqual:@"Disk A"] ||
        !self.targetButton.enabled)
        Fail(@"Folder review changed the target or highlighted the wrong share.");
    sample[@"shares"] = @[ second, first ];
    [self updateDisplay];
    if (self.sharesTable.selectedRow != 0 || ![self.shareTitle.stringValue isEqual:second[@"name"]])
        Fail(@"The share did not follow reordered data.");
    self.folderAccessChecks[second[@"path"]] = @{@"ok" : @NO};
    [self updateDisplay];
    if (![self.sharesTable.records.firstObject[@"permission"] isEqual:@"Blocked"])
        Fail(@"Changed access was hidden behind an unchanged list.");
    [self.folderAccessChecks removeObjectForKey:second[@"path"]];
    sample[@"shares"] = @[ first ];
    [self updateDisplay];
    if (self.sharesTable.selectedRow != -1 || self.removeButton.enabled || self.grantButton.enabled)
        Fail(@"A removed share is still actionable.");
    [self goToPage:0];
    if (self.addressPopup.numberOfItems != 2 || ![[self currentAddress] isEqual:@"afp://192.0.2.2:548"])
        Fail(@"Network selection was lost on return.");
    sample[@"processStatusKnown"] = @NO;
    [self updateDisplay];
    if (self.powerItem.enabled)
        Fail(@"Unknown process status enabled server actions.");
    sample[@"processStatusKnown"] = @YES;
    sample[@"running"] = @YES;
    sample[@"sockets"] = @[ socket ];
    [self goToPage:1];
    if (self.editButton.enabled || self.addButton.enabled || self.lockHint.hidden || self.powerItem.tag != 2)
        Fail(@"A protected configuration was editable while running.");
    [self goToPage:2];
    [self.socketsTable selectRowIndexes:[NSIndexSet indexSetWithIndex:0] byExtendingSelection:NO];
    if (!self.disconnectButton.enabled)
        Fail(@"The established connection could not be selected.");
    self.adminSnapshot = [sample copy];
    sample[@"running"] = @NO;
    sample[@"sockets"] = @[];
    [self updateDisplay];
    if (self.socketsTable.records.count || self.disconnectButton.enabled)
        Fail(@"A stopped server exposed a historical connection.");
    self.adminSnapshot = nil;
    self.packageStatus = @{
        @"installed" : @YES,
        @"installedVersion" : @"4.6.1",
        @"action" : @"update",
        @"canInstall" : @YES,
        @"ok" : @YES,
        @"updateAvailable" : @YES
    };
    [self goToPage:7];
    if (self.updateInstallButton.enabled || self.updateIndicated ||
        ![self.updateInstalled.stringValue isEqual:@"4.6.2"])
        Fail(@"Stale package data is actionable.");
    self.packageStatus = @{
        @"installed" : @YES,
        @"installedVersion" : @"4.6.2",
        @"latestVersion" : @"4.6.3",
        @"action" : @"update",
        @"canInstall" : @YES,
        @"ok" : @YES,
        @"updateAvailable" : @YES
    };
    [self updateDisplay];
    if (!self.updateInstallButton.enabled || !self.updateIndicated)
        Fail(@"A checked update is missing.");
    self.snapshot = before;
    self.packageStatus = package;
    self.prefs = prefs;
}

- (void)validateKeyCommands {
    if (!AFPSmokeReportPath)
        return;
    for (NSString *key in @[ @"1", @"2", @",", @"7", @"1" ]) {
        NSEvent *event = [NSEvent keyEventWithType:NSEventTypeKeyDown
                                          location:NSZeroPoint
                                     modifierFlags:NSEventModifierFlagCommand
                                         timestamp:NSProcessInfo.processInfo.systemUptime
                                      windowNumber:self.window.windowNumber
                                           context:nil
                                        characters:key
                       charactersIgnoringModifiers:key
                                         isARepeat:NO
                                           keyCode:0];
        BOOL handled = [NSApp.mainMenu performKeyEquivalent:event];
        NSNumber *page = @{@"1" : @0, @"2" : @1, @"," : @5, @"7" : @7}[key];
        if (!handled || self.page != page.integerValue ||
            self.sidebar.selectedRow != [SidebarItems() indexOfObject:page])
            Fail([NSString stringWithFormat:@"Menu shortcut Command-%@ failed.", key]);
    }
}

- (void)validateGuide:(NSString *)directory environment:(NSDictionary *)env {
    if (!AFPSmokeReportPath)
        return;
    NSMenuItem *help = [NSApp.helpMenu itemWithTitle:@"Connect from Mac OS 9…"];
    if (!help || ![NSApp sendAction:help.action to:help.target from:help])
        Fail(@"Help did not open the connection guide.");
    AFPConnectionGuide *guide = self.guide;
    NSWindow *window = guide.window;
    window.ignoresMouseEvents = YES;
    window.appearance = self.window.appearance;
    if ([env[@"AFP_TEST_COMPACT"] boolValue])
        [window setContentSize:window.contentMinSize];
    if (!window.isVisible || guide.step || guide.back.enabled || guide.jump.numberOfItems != AFPGuideCount)
        Fail(@"The guide did not open at the first step.");
    if ([env[@"AFP_EXPECT_GUIDE_IMAGES"] boolValue] && !guide.hasIllustrations)
        Fail(@"Missing Chooser illustrations.");
    for (NSInteger language = 0; language < 2; language++) {
        [guide.language selectItemAtIndex:language];
        [NSApp sendAction:guide.language.action to:guide.language.target from:guide.language];
        [guide.jump selectItemAtIndex:0];
        [NSApp sendAction:guide.jump.action to:guide.jump.target from:guide.jump];
        for (NSInteger step = 0; step < AFPGuideCount; step++) {
            if (step)
                [NSApp sendAction:guide.next.action to:guide.next.target from:guide.next];
            [window.contentView layoutSubtreeIfNeeded];
            [window display];
            [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.08]];
            if (guide.step != step || guide.jump.indexOfSelectedItem != step || guide.german != language ||
                ![guide.heading.stringValue isEqual:AFPGuideTitles(language)[step]] ||
                (guide.hasIllustrations && (!guide.picture.diagram || guide.picture.step != step)))
                Fail(@"Step, title and illustration do not match.");
            for (NSView *view in @[guide.instruction, guide.heading, guide.note, guide.jump, guide.next,
                                  guide.back, guide.detail, guide.language, guide.picture]) {
                if (view.isHiddenOrHasHiddenAncestor)
                    continue;
                NSRect rect = [window.contentView convertRect:view.bounds fromView:view];
                if (NSIsEmptyRect(rect) || !NSContainsRect(NSInsetRect(window.contentView.bounds,-2,-2),rect))
                    Fail([NSString stringWithFormat:@"Guide step %ld exceeds window: %@", (long)step, NSStringFromRect(rect)]);
                if ([view isKindOfClass:NSTextField.class] && view != guide.detail) {
                    NSSize fit = [(NSTextField *)view sizeThatFits:NSMakeSize(NSWidth(rect), CGFLOAT_MAX)];
                    if (fit.height > NSHeight(rect) + 2)
                        Fail([@"Guide text is clipped: " stringByAppendingString:[(NSTextField *)view stringValue]]);
                }
            }
            if (NSWidth(guide.jump.bounds) < 125 || NSWidth(guide.language.bounds) < 72)
                Fail(@"Step or language navigation is compressed.");
            if ([env[@"AFP_TEST_WINDOW"] boolValue]) {
                NSString *path = [directory stringByAppendingPathComponent:
                    [NSString stringWithFormat:@"guide-%@-%ld.png", language ? @"de" : @"en", (long)step+1]];
                for (NSInteger retry = 0; retry < 3; retry++) {
                    if (retry)
                        [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.25]];
                    SaveTestWindow(window, path);
                    if ([NSFileManager.defaultManager fileExistsAtPath:path])
                        break;
                }
                if (![NSFileManager.defaultManager fileExistsAtPath:path])
                    Fail(@"The guide window could not be captured.");
            }
        }
    }
    [guide previous:nil];
    if (guide.step != 4)
        Fail(@"Back did not return to share selection.");
    [guide.jump selectItemAtIndex:2];
    [guide jumpToStep:nil];
    [guide syncSnapshot:@{} address:@"afp://192.0.2.77:1548"];
    if (![guide.detail.stringValue isEqual:@"192.0.2.77:1548"])
        Fail(@"Nonstandard port was lost.");
    [guide syncSnapshot:@{} address:@""];
    if (guide.detail.stringValue.length || guide.picture.entry.length)
        Fail(@"Stale address in tutorial.");
    [guide.jump selectItemAtIndex:AFPGuideCount-1];
    [guide jumpToStep:nil];
    [guide advance:nil];
    if (window.visible)
        Fail(@"Done did not close the guide.");
}
