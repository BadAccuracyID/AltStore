#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import "ALTAnisetteData.h"

// Adaptation of https://github.com/nab138/isideload/pull/14.
// The existing macOS 27 helper remains responsible for anisette generation.
// Normalizing this getter also covers JSON and secure archives sent to AltStore.
static NSString *(*originalDeviceDescription)(id, SEL);

static NSString *normalizedDeviceDescription(id object, SEL selector)
{
    NSString *description = originalDeviceDescription(object, selector);
    if (!description) return nil;

    static NSRegularExpression *xcodeSuffix;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        xcodeSuffix = [NSRegularExpression
            regularExpressionWithPattern:@"\\s+\\(com\\.apple\\.dt\\.Xcode[^)]*\\)(?=>)"
            options:0 error:NULL];
    });
    return [xcodeSuffix stringByReplacingMatchesInString:description
        options:0 range:NSMakeRange(0, description.length) withTemplate:@""];
}

__attribute__((constructor))
static void installClientInfoFix(void)
{
    Method getter = class_getInstanceMethod([ALTAnisetteData class], @selector(deviceDescription));
    if (!getter) {
        NSLog(@"AltServerClientInfoFix: ALTAnisetteData getter unavailable.");
        return;
    }
    originalDeviceDescription = (void *)method_setImplementation(getter, (IMP)normalizedDeviceDescription);
    NSLog(@"AltServerClientInfoFix: client-info compatibility enabled.");
}
