#import <Foundation/Foundation.h>
#import "ALTAnisetteData.h"

static ALTAnisetteData *fixture(NSString *description)
{
    return [[ALTAnisetteData alloc] initWithMachineID:@"fixture-mid"
        oneTimePassword:@"fixture-otp" localUserID:@"fixture-user" routingInfo:84215040
        deviceUniqueIdentifier:@"fixture-device" deviceSerialNumber:@"fixture-serial"
        deviceDescription:description date:[NSDate dateWithTimeIntervalSince1970:100]
        locale:[NSLocale localeWithLocaleIdentifier:@"en_US"]
        timeZone:[NSTimeZone timeZoneForSecondsFromGMT:0]];
}

static void require(BOOL condition, NSString *message)
{
    if (!condition) {
        fprintf(stderr, "FAIL: %s\n", message.UTF8String);
        exit(1);
    }
}

int main(void)
{
    @autoreleasepool {
        NSString *clean = @"<MacBookPro13,2> <macOS;27.0;26A428> <com.apple.AuthKit/1>";
        NSString *old = @"<MacBookPro13,2> <macOS;27.0;26A428> <com.apple.AuthKit/1 (com.apple.dt.Xcode/3594.4.19)>";
        ALTAnisetteData *data = fixture(old);
        require([data.deviceDescription isEqual:clean], @"Normalize Xcode header");
        require([fixture(clean).deviceDescription isEqual:clean], @"Preserve already clean header");
        NSString *other = @"<Mac15,7> <macOS;27.0;26A428> <com.apple.AuthKit/1 (com.apple.akd/1)>";
        require([fixture(other).deviceDescription isEqual:other], @"Preserve unrelated client identifiers");
        ALTAnisetteData *copy = data.copy;
        require([copy.deviceDescription isEqual:clean], @"Copies preserve normalization");

        NSDictionary *expected = fixture(clean).json;
        require([data.json isEqual:expected], @"JSON sent to iPhone changes only client description");
        ALTAnisetteData *fromJSON = [[ALTAnisetteData alloc] initWithJSON:data.json];
        require([fromJSON.json isEqual:expected], @"JSON round trip preserves all anisette fields");

        NSError *error = nil;
        NSData *archive = [NSKeyedArchiver archivedDataWithRootObject:data requiringSecureCoding:YES error:&error];
        require(archive != nil && error == nil, @"Secure archive succeeds");
        ALTAnisetteData *decoded = [NSKeyedUnarchiver unarchivedObjectOfClass:ALTAnisetteData.class fromData:archive error:&error];
        require(decoded != nil && error == nil && [decoded.json isEqual:expected], @"Secure archive preserves all fields");
        puts("PASS: header, JSON, copy, and secure archive checks against packaged AltSign.");
    }
    return 0;
}
