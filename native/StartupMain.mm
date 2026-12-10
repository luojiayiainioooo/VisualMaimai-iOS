#import <UnityFramework/UnityFramework.h>

static void RecordStartup(NSString *stage, BOOL replace)
{
    NSLog(@"VisualMaimai startup: %@", stage);
    NSURL *documents = [[[NSFileManager defaultManager] URLsForDirectory:NSDocumentDirectory
                                                             inDomains:NSUserDomainMask] firstObject];
    if (documents == nil)
        return;

    [[NSFileManager defaultManager] createDirectoryAtURL:documents
                           withIntermediateDirectories:YES attributes:nil error:NULL];
    NSURL *file = [documents URLByAppendingPathComponent:@"startup-log.txt"];
    NSString *previous = replace ? nil : [NSString stringWithContentsOfURL:file
                                                                encoding:NSUTF8StringEncoding error:NULL];
    NSString *line = [NSString stringWithFormat:@"%@ %@\n", [NSDate date], stage];
    NSString *report = previous != nil ? [previous stringByAppendingString:line] : line;
    [report writeToURL:file atomically:YES encoding:NSUTF8StringEncoding error:NULL];
}

int main(int argc, char *argv[])
{
    @autoreleasepool
    {
        RecordStartup(@"Entered app main.", YES);
        NSURL *frameworkURL = [[[NSBundle mainBundle] bundleURL]
            URLByAppendingPathComponent:@"Frameworks/UnityFramework.framework" isDirectory:YES];
        NSBundle *bundle = [NSBundle bundleWithURL:frameworkURL];
        if (bundle == nil)
        {
            RecordStartup([NSString stringWithFormat:@"UnityFramework bundle missing at %@", frameworkURL.path], NO);
            return 1;
        }

        RecordStartup(@"Loading UnityFramework.", NO);
        NSError *error = nil;
        if (!bundle.isLoaded && ![bundle loadAndReturnError:&error])
        {
            RecordStartup([NSString stringWithFormat:@"UnityFramework load failed: %@", error], NO);
            return 1;
        }

        RecordStartup(@"UnityFramework loaded. Looking up its principal class.", NO);
        Class principalClass = bundle.principalClass;
        UnityFramework *framework = [principalClass getInstance];
        if (framework == nil)
        {
            RecordStartup([NSString stringWithFormat:@"Unity instance is nil. Principal class: %@", principalClass], NO);
            return 1;
        }
        if (![framework appController])
            [framework setExecuteHeader:&_mh_execute_header];

        RecordStartup(@"Entering Unity UIApplicationMain.", NO);
        [framework runUIApplicationMainWithArgc:argc argv:argv];
        RecordStartup(@"Unity UIApplicationMain returned.", NO);
        return 0;
    }
}
