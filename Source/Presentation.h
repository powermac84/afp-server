#pragma once
#import "Core.h"

// A local interface is not evidence that a listener or a remote client is reachable.
static NSArray<NSDictionary *> *AFPPreferredAddresses(NSDictionary *snapshot) {
    NSDictionary *options = snapshot[@"global"];
    NSMutableCharacterSet *separators = [NSCharacterSet.whitespaceAndNewlineCharacterSet mutableCopy];
    [separators addCharactersInString:@","];
    NSMutableSet *interfaces =
        [NSMutableSet setWithArray:[S(options[@"afp interfaces"]) componentsSeparatedByCharactersInSet:separators]];
    [interfaces removeObject:@""];
    NSString *listen = Trim(S(options[@"afp listen"]));
    NSMutableDictionary *ports = [NSMutableDictionary dictionary];
    for (NSString *endpoint in [listen componentsSeparatedByCharactersInSet:separators]) {
        NSArray *parts = [endpoint componentsSeparatedByString:@":"];
        if (endpoint.length && parts.count <= 2)
            ports[parts.firstObject] = parts.count == 2 ? parts.lastObject : @"";
    }
    NSMutableArray *result = [NSMutableArray array];
    NSMutableSet *seen = [NSMutableSet set];
    for (NSDictionary *__strong row in snapshot[@"addresses"]) {
        NSString *ip = S(row[@"address"]);
        if (interfaces.count && ![interfaces containsObject:S(row[@"interface"])])
            continue;
        if (!ip.length || [seen containsObject:ip])
            continue;
        if (listen.length) {
            NSString *port = ports[ip] ?: ports[@"0.0.0.0"];
            if (!port)
                continue;
            if (port.length) {
                NSMutableDictionary *withPort = [row mutableCopy];
                withPort[@"port"] = port;
                row = withPort;
            }
        }
        [seen addObject:ip];
        [result addObject:row];
    }
    return result;
}

static NSString *AFPLocalURL(NSDictionary *snapshot, NSDictionary *address) {
    NSString *ip = S(address[@"address"]);
    if (!ip.length)
        return @"";
    NSString *port = S(address[@"port"]);
    if (!port.length)
        port = S(snapshot[@"global"][@"afp port"]);
    if (!port.length)
        port = @"548";
    return [NSString stringWithFormat:@"afp://%@:%@", ip, port];
}

// A refresh can reorder a table or replace an object at the same row number.
// Ambiguous and stale selections must not carry over to another object.
static NSInteger AFPMatchingRow(NSInteger tableTag, NSDictionary *selected, NSArray *rows) {
    if (!selected)
        return -1;
    NSArray *keys;
    switch (tableTag) {
    case 11:
        keys = @[ @"section", @"path" ];
        break;
    case 12:
        keys = @[ @"pid", @"user", @"client", @"login" ];
        break;
    case 13:
        keys = @[ @"pid", @"local", @"remote", @"state" ];
        break;
    case 14:
        keys = @[ @"uid", @"name" ];
        break;
    default:
        return -1;
    }
    NSInteger match = -1;
    for (NSUInteger i = 0; i < rows.count; i++) {
        BOOL same = YES;
        for (NSString *key in keys) {
            if (![selected[key] isEqual:rows[i][key]]) {
                same = NO;
                break;
            }
        }
        if (!same)
            continue;
        if (match >= 0)
            return -1;
        match = (NSInteger)i;
    }
    return match;
}

static NSString *AFPInstalledVersion(NSDictionary *snapshot) {
    NSArray *version =
        Match(@"(?i)(?:netatalk[^0-9]*)?([0-9]{1,9}[.][0-9]{1,9}(?:[.][0-9]{1,9})?)", S(snapshot[@"version"]));
    return version.count > 1 ? version[1] : @"";
}

// Homebrew can change Netatalk outside the app. A cached install/update action
// no longer describes the local software once the installed version differs.
static BOOL AFPStalePackageCheck(NSDictionary *snapshot, NSDictionary *cached) {
    if (!snapshot[@"binary"] || !cached[@"installed"])
        return NO;
    if ((S(snapshot[@"binary"]).length > 0) != [cached[@"installed"] boolValue])
        return YES;
    NSString *version = AFPInstalledVersion(snapshot);
    return version.length && ![version isEqual:S(cached[@"installedVersion"])];
}

// AppleShare's Server IP Address dialog accepts host[:port], not an AFP URL.
static NSString *AFPChooserAddress(NSString *url) {
    NSArray *parts = Match(@"^afp://([0-9]{1,3}(?:[.][0-9]{1,3}){3}):([0-9]{1,5})\\z", url);
    if (parts.count != 3)
        return @"";
    for (NSString *octet in [parts[1] componentsSeparatedByString:@"."])
        if (octet.integerValue > 255)
            return @"";
    NSInteger port = [parts[2] integerValue];
    if (port < 1 || port > 65535)
        return @"";
    return port == 548 ? parts[1] : [NSString stringWithFormat:@"%@:%ld", parts[1], (long)port];
}

static NSString *AFPGuideShareNames(NSArray *shares) {
    NSMutableArray *names = [NSMutableArray array];
    for (NSDictionary *row in shares) {
        NSString *name = Trim(row[@"name"]);
        if (name.length)
            [names addObject:name];
    }
    return [names componentsJoinedByString:@"  ·  "];
}
