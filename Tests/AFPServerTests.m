#import <XCTest/XCTest.h>
#import "Core.h"
#import "Presentation.h"
@interface AFPServerTests : XCTestCase
@end
@implementation AFPServerTests

- (void)testObjectHeaderIsNotUsedForTheFirstProperty {
    XCTAssertNoThrow(AFPAssertObjectLayout());
    Ivar field = class_getInstanceVariable([AFPConfig class], "_original");
    XCTAssertNotEqual(field, (Ivar)NULL);
    XCTAssertGreaterThanOrEqual(ivar_getOffset(field), (ptrdiff_t)class_getInstanceSize([NSObject class]));
}

- (void)testCoreRegressionSuite {
    NSDictionary *report = CoreSelfTest();
    XCTAssertTrue([report[@"ok"] boolValue], @"%@", report);
}

- (void)testRepeatedConfigurationInitializationAndRelease {
    for (NSUInteger i = 0; i < 1000; i++) {
        @autoreleasepool {
            NSString *text = @"[Global]\nserver name=Test\n[Classic]\npath=/tmp/afp-xcode-test\n";
            AFPConfig *config = [[AFPConfig alloc] initWithText:text];
            XCTAssertEqualObjects(config.original, text);
            XCTAssertEqual([[config shares] count], (NSUInteger)1);
        }
    }
}

- (void)testAddressesKeepDiscoveryOrderAndFirstOccurrenceOfEachIP {
    NSDictionary *first = @{@"interface" : @"en0", @"address" : @"192.0.2.10"};
    NSDictionary *second = @{@"interface" : @"en1", @"address" : @"192.0.2.11"};
    NSDictionary *alias = @{@"interface" : @"en2", @"address" : @"192.0.2.10"};
    NSArray *addresses = @[ first, second, alias, second ];
    NSArray *expected = @[ first, second ];
    XCTAssertEqualObjects(AFPPreferredAddresses(@{@"addresses" : addresses}), expected);
    NSDictionary *blank = @{@"addresses" : addresses, @"global" : @{@"afp interfaces" : @""}};
    XCTAssertEqualObjects(AFPPreferredAddresses(blank), expected);
    XCTAssertEqual(AFPPreferredAddresses(@{}).count, 0u);
}

- (void)testInterfaceFilterRunsBeforeDeduplicationAndPreservesAddressOrder {
    NSDictionary *excluded = @{@"interface" : @"en10", @"address" : @"192.0.2.1"};
    NSDictionary *first = @{@"interface" : @"en2", @"address" : @"192.0.2.2"};
    NSDictionary *second = @{@"interface" : @"en1", @"address" : @"192.0.2.1"};
    NSDictionary *third = @{@"interface" : @"en3", @"address" : @"192.0.2.3"};
    NSDictionary *snapshot = @{
        @"addresses" : @[ excluded, first, second, third, first ],
        @"global" : @{@"afp interfaces" : @"en1, en3  en2"}
    };
    NSArray *expected = @[ first, second, third ];
    XCTAssertEqualObjects(AFPPreferredAddresses(snapshot), expected);
}

- (void)testUnmatchedInterfaceDoesNotSuggestAnUnrelatedAddress {
    NSDictionary *snapshot = @{
        @"addresses" : @[ @{@"interface" : @"en10", @"address" : @"192.0.2.1"} ],
        @"global" : @{@"afp interfaces" : @"en1"}
    };
    XCTAssertEqual(AFPPreferredAddresses(snapshot).count, 0u);
}

- (void)testCopyAddressUsesSelectedAddressAndConfiguredPort {
    NSDictionary *address = @{@"interface" : @"en2", @"address" : @"192.0.2.10"};
    NSDictionary *snapshot = @{@"global" : @{@"afp port" : @"10548"}};
    XCTAssertEqualObjects(AFPLocalURL(@{}, address), @"afp://192.0.2.10:548");
    XCTAssertEqualObjects(AFPLocalURL(snapshot, address), @"afp://192.0.2.10:10548");
    XCTAssertEqualObjects(AFPLocalURL(snapshot, nil), @"");
    XCTAssertEqualObjects(AFPLocalURL(snapshot, @{@"interface" : @"en2"}), @"");
}

- (void)checkRefreshForTable:(NSInteger)tag
                    identity:(NSDictionary *)identity
                 changingKey:(NSString *)key
                        from:(NSString *)oldValue
                          to:(NSString *)newValue {
    NSMutableDictionary *selection = [identity mutableCopy];
    selection[key] = oldValue;
    NSMutableDictionary *updated = [identity mutableCopy];
    updated[key] = newValue;
    XCTAssertEqual(AFPMatchingRow(tag, nil, @[ updated ]), -1);
    XCTAssertEqual(AFPMatchingRow(tag, selection, @[]), -1);
    XCTAssertEqual(AFPMatchingRow(tag, selection, @[ updated, selection ]), -1,
                   @"An ambiguous row must clear the selection in table %ld", (long)tag);
    for (NSString *identityKey in identity) {
        NSMutableDictionary *other = [updated mutableCopy];
        other[identityKey] = [identity[identityKey] stringByAppendingString:@"2"];
        XCTAssertEqual(AFPMatchingRow(tag, selection, @[ other ]), -1, @"Table %ld must distinguish changes to %@",
                       (long)tag, identityKey);
        XCTAssertEqual(AFPMatchingRow(tag, selection, @[ other, updated ]), 1);
        XCTAssertEqual(AFPMatchingRow(tag, selection, @[ updated, other ]), 0);
    }
}

- (void)testShareAndAccountSelectionSurviveRefreshOnlyForSameIdentity {
    [self checkRefreshForTable:11
                      identity:@{@"section" : @"Work", @"path" : @"/Volumes/Work"}
                   changingKey:@"name"
                          from:@"Drafts"
                            to:@"Review"];
    [self checkRefreshForTable:14
                      identity:@{@"uid" : @"502", @"name" : @"guestwriter"}
                   changingKey:@"display"
                          from:@"Writer"
                            to:@"Guest Writer"];
}

- (void)testSessionAndSocketSelectionCannotFollowAnotherClientOrReusedPID {
    [self checkRefreshForTable:12
                      identity:@{@"pid" : @"415", @"user" : @"writer", @"client" : @"192.0.2.5", @"login" : @"09:10"}
                   changingKey:@"state"
                          from:@"active"
                            to:@"idle"];
    [self checkRefreshForTable:13
                      identity:@{
                          @"pid" : @"415",
                          @"local" : @"192.0.2.1:548",
                          @"remote" : @"192.0.2.5:2014",
                          @"state" : @"ESTABLISHED"
                      }
                   changingKey:@"fd"
                          from:@"7"
                            to:@"9"];
}

- (void)testExplicitListenEndpointsUseTheirOwnPorts {
    NSDictionary *config = @{@"afp listen" : @"192.0.2.4:10548 192.0.2.9", @"afp port" : @"777"};
    NSDictionary *snapshot = @{
        @"global" : config,
        @"addresses" : @[ @{@"address" : @"192.0.2.3"}, @{@"address" : @"192.0.2.4"}, @{@"address" : @"192.0.2.9"} ]
    };
    NSArray *addresses = AFPPreferredAddresses(snapshot);
    XCTAssertEqual(addresses.count, 2u);
    XCTAssertEqualObjects(AFPLocalURL(snapshot, addresses.firstObject), @"afp://192.0.2.4:10548");
    XCTAssertEqualObjects(AFPLocalURL(snapshot, addresses.lastObject), @"afp://192.0.2.9:777");
}

- (void)testAnExternalUpdateInvalidatesTheSavedInstallAction {
    NSDictionary *snapshot =
        @{@"binary" : @"/opt/homebrew/sbin/netatalk", @"version" : @"netatalk 4.6.2 - file server"};
    XCTAssertEqualObjects(AFPInstalledVersion(snapshot), @"4.6.2");
    XCTAssertFalse(AFPStalePackageCheck(snapshot, @{@"installed" : @YES, @"installedVersion" : @"4.6.2"}));
    XCTAssertTrue(AFPStalePackageCheck(snapshot, @{@"installed" : @YES, @"installedVersion" : @"4.6.1"}));
    XCTAssertTrue(AFPStalePackageCheck(snapshot, @{@"installed" : @NO}));
    XCTAssertTrue(AFPStalePackageCheck(@{@"binary" : @""}, @{@"installed" : @YES}));
    XCTAssertFalse(AFPStalePackageCheck(@{}, @{}));
}

- (void)testDisconnectRequiresBothSocketEndpointsAndAnEstablishedConnection {
    NSDictionary *row =
        @{@"pid" : @"42", @"local" : @"192.0.2.2:548", @"remote" : @"192.0.2.3:4521", @"state" : @"ESTABLISHED"};
    XCTAssertTrue(AFPMatchesConnection(row, row));
    XCTAssertFalse(AFPMatchesConnection(row, @{@"pid" : @"42"}));
    for (NSString *field in @[ @"pid", @"local", @"remote", @"state" ]) {
        NSMutableDictionary *replacement = [row mutableCopy];
        replacement[field] = @"changed";
        XCTAssertFalse(AFPMatchesConnection(replacement, row));
    }
}

- (void)testChooserUsesBareIPForDefaultPort {
    XCTAssertEqualObjects(AFPChooserAddress(@"afp://192.0.2.1:548"), @"192.0.2.1");
    XCTAssertEqualObjects(AFPChooserAddress(@"afp://192.0.2.1:1548"), @"192.0.2.1:1548");
}

- (void)testChooserPrefersPortOnListenEndpoint {
    NSDictionary *snapshot = @{@"global":@{@"afp listen":@"192.0.2.1:2222", @"afp port":@"548"},
        @"addresses":@[@{@"address":@"192.0.2.1",@"interface":@"en0"}]};
    XCTAssertEqualObjects(AFPChooserAddress(AFPLocalURL(snapshot, AFPPreferredAddresses(snapshot).firstObject)),
                          @"192.0.2.1:2222");
}

- (void)testGuideHasNoFallbackAddressOrMalformedEndpoint {
    for (NSString *bad in @[@"", @"afp://:548", @"afp://192.0.2.999:548", @"afp://192.0.2.10:0",
                            @"afp://192.0.2.10:65536", @"afp://192.0.2.10:548/Files", @"afp://192.0.2.1:x"])
        XCTAssertEqualObjects(AFPChooserAddress(bad), @"");
}

- (void)testGuideOnlyNamesConfiguredShares {
    NSArray *rows = @[@{@"name":@"Disk A",@"path":@"/private/example"},@{@"name":@"Disk B"},@{}];
    XCTAssertEqualObjects(AFPGuideShareNames(rows), @"Disk A  ·  Disk B");
    XCTAssertEqualObjects(AFPGuideShareNames(@[]), @"");
}

@end
