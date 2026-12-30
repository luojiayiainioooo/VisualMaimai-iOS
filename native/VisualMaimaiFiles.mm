#import <UIKit/UIKit.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

extern "C" UIViewController *UnityGetGLViewController(void);
extern "C" void UnitySendMessage(const char *objectName, const char *methodName, const char *message);

static void VMTrace(NSString *message)
{
    NSLog(@"VisualMaimai files: %@", message);
    @synchronized([NSFileManager class]) {
        NSURL *documents = [[[NSFileManager defaultManager] URLsForDirectory:NSDocumentDirectory
            inDomains:NSUserDomainMask] firstObject];
        if (documents == nil) return;
        [[NSFileManager defaultManager] createDirectoryAtURL:documents
            withIntermediateDirectories:YES attributes:nil error:NULL];
        NSURL *url = [documents URLByAppendingPathComponent:@"startup-log.txt"];
        NSString *line = [NSString stringWithFormat:@"%@ Files: %@\n", [NSDate date], message];
        NSData *data = [line dataUsingEncoding:NSUTF8StringEncoding];
        if (![[NSFileManager defaultManager] fileExistsAtPath:url.path])
            [data writeToURL:url atomically:YES];
        else {
            NSFileHandle *handle = [NSFileHandle fileHandleForWritingAtPath:url.path];
            @try {
                [handle seekToEndOfFile];
                [handle writeData:data];
            } @catch (NSException *exception) {
                NSLog(@"VisualMaimai file log write failed: %@", exception.reason);
            } @finally {
                [handle closeFile];
            }
        }
    }
}

extern "C" void VMLogDocumentEvent(const char *message)
{
    VMTrace(message ? [NSString stringWithUTF8String:message] : @"(empty event)");
}

static UIViewController *VMTopController(UIViewController *controller)
{
    for (NSUInteger depth = 0; controller != nil && depth < 32; depth++) {
        UIViewController *next = nil;
        if (controller.presentedViewController != nil && !controller.presentedViewController.isBeingDismissed)
            next = controller.presentedViewController;
        else if ([controller isKindOfClass:[UINavigationController class]])
            next = ((UINavigationController *)controller).visibleViewController;
        else if ([controller isKindOfClass:[UITabBarController class]])
            next = ((UITabBarController *)controller).selectedViewController;
        if (next == nil || next == controller) break;
        controller = next;
    }
    return controller;
}

static UIViewController *VMVisibleViewController(void)
{
    UIViewController *controller = VMTopController(UnityGetGLViewController());
    if (controller.isViewLoaded && controller.view.window != nil) return controller;
    UIApplication *application = [UIApplication sharedApplication];
    // 容器模式下优先使用实际前台窗口中的控制器。
    for (UIScene *scene in application.connectedScenes) {
        if (![scene isKindOfClass:[UIWindowScene class]] ||
            scene.activationState != UISceneActivationStateForegroundActive) continue;
        for (UIWindow *window in ((UIWindowScene *)scene).windows) {
            if (!window.isKeyWindow || window.hidden) continue;
            controller = VMTopController(window.rootViewController);
            if (controller.isViewLoaded && controller.view.window != nil) return controller;
        }
    }
    return nil;
}

static void VMReportProgress(NSString *receiver, NSString *message)
{
    if (receiver.length == 0) return;
    UnitySendMessage(receiver.UTF8String, "ReceiveProgress", (message ?: @"").UTF8String);
}

static void VMReportPaths(NSString *receiver, NSArray<NSString *> *paths, NSString *error)
{
    if (receiver.length == 0) return;
    NSDictionary *payload = @{@"paths": paths ?: @[], @"error": error ?: @""};
    NSData *data = [NSJSONSerialization dataWithJSONObject:payload options:0 error:NULL];
    NSString *json = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
    VMTrace([NSString stringWithFormat:@"Sending callback: %lu file(s), error=%@",
        (unsigned long)paths.count, error ?: @"none"]);
    UnitySendMessage(receiver.UTF8String, "ReceiveDocuments", json.UTF8String ?: "{\"paths\":[]}");
}

static void VMShowError(NSString *message)
{
    VMTrace(message);
    UIViewController *presenter = VMVisibleViewController();
    if (presenter == nil) return;
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"文件操作失败"
        message:message preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleDefault handler:nil]];
    [presenter presentViewController:alert animated:YES completion:nil];
}

@interface VMDocumentReceiver : NSObject<UIDocumentPickerDelegate, UIAdaptivePresentationControllerDelegate>
@property(nonatomic, copy) NSString *receiver;
@property(nonatomic) BOOL exporting;
@property(nonatomic) BOOL folderMode;
@property(nonatomic) BOOL completed;
@property(nonatomic) BOOL selected;
@end

static VMDocumentReceiver *activeReceiver;

static BOOL VMIsAllowedChartExtension(NSString *ext)
{
    static NSSet<NSString *> *allowed = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        allowed = [NSSet setWithArray:@[
            @"mp3", @"ogg", @"wav",
            @"txt", @"json",
            @"png", @"jpg", @"jpeg",
            @"mp4", @"mov", @"m4v"
        ]];
    });
    return ext.length > 0 && [allowed containsObject:ext.lowercaseString];
}

static NSURL *VMResolveChartFolder(NSURL *rootUrl, NSFileManager *fileManager)
{
    NSURL *current = rootUrl;
    NSArray<NSURLResourceKey> *keys = @[NSURLIsDirectoryKey, NSURLIsSymbolicLinkKey, NSURLIsHiddenKey];
    for (int depth = 0; depth < 2; depth++) {
        NSArray<NSURL *> *items = [fileManager contentsOfDirectoryAtURL:current
            includingPropertiesForKeys:keys
            options:NSDirectoryEnumerationSkipsHiddenFiles
            error:NULL];
        if (items.count == 0) break;
        BOOL hasChartFile = NO;
        NSMutableArray<NSURL *> *subDirs = [NSMutableArray array];
        for (NSURL *item in items) {
            NSNumber *isSymlink = nil;
            [item getResourceValue:&isSymlink forKey:NSURLIsSymbolicLinkKey error:NULL];
            if (isSymlink.boolValue) continue;
            NSNumber *isDir = nil;
            [item getResourceValue:&isDir forKey:NSURLIsDirectoryKey error:NULL];
            if (isDir.boolValue) {
                [subDirs addObject:item];
            } else if (VMIsAllowedChartExtension(item.pathExtension)) {
                hasChartFile = YES;
            }
        }
        if (hasChartFile || subDirs.count != 1) break;
        current = subDirs.firstObject;
    }
    return current;
}

@implementation VMDocumentReceiver
- (void)finishWithPaths:(NSArray<NSString *> *)paths error:(NSString *)error
{
    if (self.completed) return;
    self.completed = YES;
    if (!self.exporting) {
        VMReportProgress(self.receiver, @"");
        VMReportPaths(self.receiver, paths, error);
    } else if (error.length > 0) {
        VMShowError(error);
    }
    // activeReceiver 是 delegate 的强引用，处理完成后再释放。
    if (activeReceiver == self) activeReceiver = nil;
}

- (void)documentPickerWasCancelled:(UIDocumentPickerViewController *)controller
{
    VMTrace(@"Document picker cancelled.");
    [self finishWithPaths:@[] error:nil];
}

- (void)presentationControllerDidDismiss:(UIPresentationController *)presentationController
{
    VMTrace(@"Document picker dismissed.");
    if (!self.selected) [self finishWithPaths:@[] error:nil];
}

- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls
{
    self.selected = YES;
    VMTrace([NSString stringWithFormat:@"Document picker selected %lu URL(s); export=%d; folder=%d.",
        (unsigned long)urls.count, self.exporting, self.folderMode]);
    if (self.exporting) {
        [self finishWithPaths:@[] error:nil];
        return;
    }
    BOOL isFolderMode = self.folderMode;
    VMReportProgress(self.receiver, @"正在导入文件（含大文件/PV 请稍候）…");
    // 使用高优先级后台队列，并直接写入 Documents/Charts/.incoming 避免 C# 侧二次拷贝大文件。
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSMutableArray<NSString *> *paths = [NSMutableArray array];
        NSMutableArray<NSString *> *errors = [NSMutableArray array];
        NSFileManager *fileManager = [NSFileManager defaultManager];
        NSURL *documentsUrl = [[fileManager URLsForDirectory:NSDocumentDirectory inDomains:NSUserDomainMask] firstObject];
        NSString *incomingRoot = documentsUrl != nil
            ? [[documentsUrl.path stringByAppendingPathComponent:@"Charts"] stringByAppendingPathComponent:@".incoming"]
            : [NSTemporaryDirectory() stringByAppendingPathComponent:@"VisualMaimaiImports"];
        NSString *batchDir = [incomingRoot stringByAppendingPathComponent:NSUUID.UUID.UUIDString];

        for (NSURL *url in urls) {
            if (!url.isFileURL || url.path == nil) continue;
            BOOL accessed = [url startAccessingSecurityScopedResource];
            @try {
                __block NSError *error = nil;
                if (isFolderMode) {
                    NSFileCoordinator *coordinator = [[NSFileCoordinator alloc] initWithFilePresenter:nil];
                    NSError *coordError = nil;
                    [coordinator coordinateReadingItemAtURL:url options:0 error:&coordError byAccessor:^(NSURL *newURL) {
                        NSURL *sourceFolder = VMResolveChartFolder(newURL, fileManager);
                        NSString *folderName = sourceFolder.lastPathComponent.length > 0 ? sourceFolder.lastPathComponent : @"chart-folder";
                        NSString *destFolder = [batchDir stringByAppendingPathComponent:folderName];
                        if ([fileManager createDirectoryAtPath:destFolder withIntermediateDirectories:YES attributes:nil error:&error]) {
                            NSArray<NSURLResourceKey> *keys = @[NSURLIsDirectoryKey, NSURLIsSymbolicLinkKey];
                            NSArray<NSURL *> *items = [fileManager contentsOfDirectoryAtURL:sourceFolder
                                includingPropertiesForKeys:keys
                                options:NSDirectoryEnumerationSkipsHiddenFiles
                                error:&error];
                            NSUInteger copiedCount = 0;
                            for (NSURL *item in items) {
                                NSNumber *isSymlink = nil;
                                NSNumber *isDir = nil;
                                [item getResourceValue:&isSymlink forKey:NSURLIsSymbolicLinkKey error:NULL];
                                [item getResourceValue:&isDir forKey:NSURLIsDirectoryKey error:NULL];
                                if (isSymlink.boolValue || isDir.boolValue) continue;
                                if (!VMIsAllowedChartExtension(item.pathExtension)) continue;
                                NSString *fileName = item.lastPathComponent;
                                if (fileName.length == 0) continue;
                                NSURL *destFile = [NSURL fileURLWithPath:[destFolder stringByAppendingPathComponent:fileName]];
                                NSError *copyErr = nil;
                                if ([fileManager copyItemAtURL:item toURL:destFile error:&copyErr]) {
                                    copiedCount++;
                                } else if (copyErr != nil) {
                                    VMTrace([NSString stringWithFormat:@"Copy failed for %@: %@", fileName, copyErr.localizedDescription]);
                                    if (error == nil) error = copyErr;
                                }
                            }
                            if (copiedCount > 0) {
                                [paths addObject:destFolder];
                                VMTrace([NSString stringWithFormat:@"Copied folder %@ (%lu files).", folderName, (unsigned long)copiedCount]);
                            } else if (error == nil) {
                                [errors addObject:@"所选文件夹中未找到可识别的谱面/音频/背景/PV 文件。"];
                            }
                        }
                    }];
                    if (coordError != nil && paths.count == 0) {
                        [errors addObject:coordError.localizedDescription];
                    }
                } else {
                    if ([fileManager createDirectoryAtPath:batchDir withIntermediateDirectories:YES attributes:nil error:&error]) {
                        NSString *name = url.lastPathComponent.length > 0 ? url.lastPathComponent : @"imported-file";
                        NSString *destPath = [batchDir stringByAppendingPathComponent:name];
                        if ([fileManager fileExistsAtPath:destPath]) {
                            [fileManager removeItemAtPath:destPath error:NULL];
                        }
                        NSURL *destination = [NSURL fileURLWithPath:destPath];
                        if ([fileManager copyItemAtURL:url toURL:destination error:&error]) {
                            [paths addObject:destination.path];
                            VMTrace([NSString stringWithFormat:@"Copied selected file: %@", name]);
                        }
                    }
                }
                if (error != nil && paths.count == 0) [errors addObject:error.localizedDescription];
            } @finally {
                if (accessed) [url stopAccessingSecurityScopedResource];
            }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            [self finishWithPaths:paths error:errors.count > 0 ? [errors componentsJoinedByString:@"\n"] : nil];
        });
    });
}
@end

extern "C" void VMOpenDocuments(const char *receiver, const char *extensions, int multiple)
{
    NSString *objectName = receiver ? [NSString stringWithUTF8String:receiver] : @"";
    NSString *fileExtensions = extensions ? [NSString stringWithUTF8String:extensions] : @"*";
    VMTrace([NSString stringWithFormat:@"Native open requested: %@", fileExtensions]);
    dispatch_async(dispatch_get_main_queue(), ^{
        UIViewController *controller = VMVisibleViewController();
        if (controller == nil || activeReceiver != nil) {
            NSString *reason = controller == nil ? @"未找到可显示文件窗口的前台界面。" : @"已有文件窗口正在使用，请先关闭它。";
            VMReportPaths(objectName, @[], reason);
            return;
        }
        @try {
            BOOL isFolderMode = [[fileExtensions lowercaseString] isEqualToString:@"folder"];
            UIDocumentPickerViewController *picker = nil;
            if (isFolderMode) {
                // iOS 规范要求 UTTypeFolder 不能使用 asCopy:YES
                picker = [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[UTTypeFolder]];
            } else {
                NSMutableArray<UTType *> *types = [NSMutableArray array];
                for (NSString *extension in [fileExtensions componentsSeparatedByString:@","]) {
                    if ([extension isEqualToString:@"*"]) { [types removeAllObjects]; break; }
                    UTType *type = [UTType typeWithFilenameExtension:extension];
                    if (type == nil && [extension isEqualToString:@"ogg"])
                        type = [UTType importedTypeWithIdentifier:@"org.xiph.ogg" conformingToType:UTTypeAudio];
                    if (type != nil && ![types containsObject:type]) [types addObject:type];
                }
                if (types.count == 0) [types addObject:UTTypeItem];
                picker = [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:types asCopy:YES];
            }
            VMDocumentReceiver *delegate = [VMDocumentReceiver new];
            delegate.receiver = objectName;
            delegate.folderMode = isFolderMode;
            activeReceiver = delegate;
            picker.delegate = delegate;
            picker.presentationController.delegate = delegate;
            picker.allowsMultipleSelection = (!isFolderMode && multiple != 0);
            VMTrace([NSString stringWithFormat:@"Presenting document picker from %@.", NSStringFromClass(controller.class)]);
            [controller presentViewController:picker animated:YES completion:^{
                VMTrace(@"Document picker presentation completed.");
            }];
        } @catch (NSException *exception) {
            activeReceiver = nil;
            VMReportPaths(objectName, @[], exception.reason);
            VMShowError(exception.reason);
        }
    });
}

extern "C" void VMExportDocument(const char *path)
{
    NSString *file = path ? [NSString stringWithUTF8String:path] : @"";
    VMTrace([NSString stringWithFormat:@"Native export requested: %@", file.lastPathComponent]);
    dispatch_async(dispatch_get_main_queue(), ^{
        UIViewController *controller = VMVisibleViewController();
        if (controller == nil || activeReceiver != nil) {
            VMShowError(@"无法显示保存窗口，或已有文件窗口正在使用。");
            return;
        }
        if (![[NSFileManager defaultManager] fileExistsAtPath:file]) {
            VMShowError(@"未找到要导出的文件。");
            return;
        }
        @try {
            UIDocumentPickerViewController *picker = [[UIDocumentPickerViewController alloc]
                initForExportingURLs:@[[NSURL fileURLWithPath:file]] asCopy:YES];
            VMDocumentReceiver *delegate = [VMDocumentReceiver new];
            delegate.exporting = YES;
            activeReceiver = delegate;
            picker.delegate = delegate;
            picker.presentationController.delegate = delegate;
            [controller presentViewController:picker animated:YES completion:^{
                VMTrace(@"Export picker presentation completed.");
            }];
        } @catch (NSException *exception) {
            activeReceiver = nil;
            VMShowError(exception.reason);
        }
    });
}
