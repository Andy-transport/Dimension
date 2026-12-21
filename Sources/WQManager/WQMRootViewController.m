//
//  WQMRootViewController.m
//  Dimension 融入 WQManager 的根控制器包装，逻辑对齐上游 SceneDelegate
//  的 showLegalGateIfNeeded / prepareStorageThen / 语言重建，区别只在
//  宿主从独立 App 的 window 换成 Dimension 工具页的子控制器。
//  分享扩展与 wqmanager:// 深链未融入（Dimension 无对应扩展），
//  备份导入走页内「导入备份」文件选择器。
//

#import "WQMRootViewController.h"
#import "WQMBackupStorage.h"
#import "WQMBackupStore.h"
#import "WQMConsentStore.h"
#import "WQMEncryptedBackupReader.h"
#import "WQMHousekeeping.h"
#import "WQMKeyChange.h"
#import "WQMKeyStore.h"
#import "WQMLanguageManager.h"
#import "WQMLegalViewController.h"
#import "WQMLongOperationBanner.h"
#import "WQMMainTabBarController.h"
#import "WQMMigrationTransfer.h"
#import "WQMPreferences.h"
#import "WQMRestoreService.h"
#import "WQMStorageMigration.h"
#import "WQMStorageMigrationViewController.h"
#import "WQMStorageService.h"
#import "WQMTheme.h"

@interface WQMRootViewController ()
@property (nonatomic, strong, nullable) UIViewController *contentController;
@property (nonatomic) BOOL storagePreparing;
@property (nonatomic) BOOL storagePrepared;
@end

@implementation WQMRootViewController

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.view.backgroundColor = WQMTheme.canvasColor;
    [NSNotificationCenter.defaultCenter addObserver:self
                                           selector:@selector(languageDidChange:)
                                               name:WQMLanguageDidChangeNotification
                                             object:nil];
    [self showLegalGateIfNeeded];
    [self prepareStorageOnce];
}

- (void)viewDidAppear:(BOOL)animated
{
    [super viewDidAppear:animated];
    [self consumePendingImport];
}

/// Dimension 深链/文件打开的待处理项（RootView 存入 UserDefaults）：
/// 迁移码先经 WQMMigrationCode 校验，备份文件走主界面的导入入口。
/// 法律门未过时不消费，同意后再处理。
- (void)consumePendingImport
{
    if (![WQMConsentStore hasAcceptedCurrentDisclaimer]) return;
    if (![self.contentController isKindOfClass:WQMMainTabBarController.class]) return;
    WQMMainTabBarController *main = (WQMMainTabBarController *)self.contentController;
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    NSString *code = [defaults stringForKey:@"wqmanager.pendingMigrationCode"];
    if (code.length) {
        [defaults removeObjectForKey:@"wqmanager.pendingMigrationCode"];
        if ([WQMMigrationCode parse:code] || [WQMMigrationCode isLegacyCode:code]) {
            [main openMigrationCode:code];
            return;
        }
    }
    NSString *path = [defaults stringForKey:@"wqmanager.pendingImportPath"];
    if (path.length) {
        [defaults removeObjectForKey:@"wqmanager.pendingImportPath"];
        [main openSharedBackupAtURL:[NSURL fileURLWithPath:path]];
    }
}

- (void)dealloc
{
    [NSNotificationCenter.defaultCenter removeObserver:self];
}

#pragma mark - 子控制器

- (void)setContentController:(UIViewController *)controller
{
    if (_contentController == controller) return;
    [_contentController willMoveToParentViewController:nil];
    [_contentController.view removeFromSuperview];
    [_contentController removeFromParentViewController];
    _contentController = controller;
    if (!controller) return;
    [self addChildViewController:controller];
    controller.view.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:controller.view];
    [NSLayoutConstraint activateConstraints:@[
        [controller.view.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [controller.view.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [controller.view.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [controller.view.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
    ]];
    [controller didMoveToParentViewController:self];
}

/// 与上游 showLegalGateIfNeeded 一致：未同意免责协议先过法律门，
/// 同意后换成主 tab 界面。
- (void)showLegalGateIfNeeded
{
    if ([WQMConsentStore hasAcceptedCurrentDisclaimer]) {
        self.contentController = [WQMMainTabBarController new];
        return;
    }
    WQMLegalViewController *legal = [WQMLegalViewController new];
    __weak typeof(self) weakSelf = self;
    legal.acceptanceHandler = ^{
        weakSelf.contentController = [WQMMainTabBarController new];
        dispatch_async(dispatch_get_main_queue(), ^{ [weakSelf consumePendingImport]; });
    };
    UINavigationController *navigation = [[UINavigationController alloc] initWithRootViewController:legal];
    navigation.navigationBar.prefersLargeTitles = YES;
    [WQMTheme configureNavigationBar:navigation.navigationBar];
    self.contentController = navigation;
}

- (void)languageDidChange:(__unused NSNotification *)notification
{
    dispatch_async(dispatch_get_main_queue(), ^{
        NSInteger selectedIndex = 0;
        if ([self.contentController isKindOfClass:WQMMainTabBarController.class]) {
            selectedIndex = ((WQMMainTabBarController *)self.contentController).selectedIndex;
        }
        [self showLegalGateIfNeeded];
        if ([self.contentController isKindOfClass:WQMMainTabBarController.class]) {
            ((WQMMainTabBarController *)self.contentController).selectedIndex = selectedIndex;
        }
    });
}

#pragma mark - 存储准备（上游 prepareStorageThen + 启动 housekeeping）

- (void)prepareStorageOnce
{
    if (self.storagePrepared || self.storagePreparing) return;
    BOOL needed = [WQMStorageMigration isNeeded];
    BOOL notice = !needed && [WQMStorageMigration shouldShowSummary];
    if (!needed) [WQMBackupStorage prepareDirectories];
    if (!needed && !notice) {
        [self finishStoragePreparation];
        return;
    }
    WQMStorageMigrationViewController *migration = [WQMStorageMigrationViewController new];
    migration.summaryOnly = notice;
    self.storagePreparing = YES;
    __weak typeof(self) weakSelf = self;
    migration.finishHandler = ^(BOOL openSettings) {
        weakSelf.storagePreparing = NO;
        [weakSelf finishStoragePreparation];
        UIViewController *content = weakSelf.contentController;
        if (openSettings && [content isKindOfClass:WQMMainTabBarController.class]) {
            [(WQMMainTabBarController *)content openBackupStorageSettings];
        }
    };
    dispatch_async(dispatch_get_main_queue(), ^{
        UIViewController *presenter = self;
        while (presenter.presentedViewController) presenter = presenter.presentedViewController;
        [presenter presentViewController:migration animated:YES completion:nil];
    });
}

- (void)finishStoragePreparation
{
    if (self.storagePrepared) return;
    self.storagePrepared = YES;
    NSArray<NSString *> *legacy = WQMStorageMigration.movedLegacyBackups;
    if (legacy.count) {
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
            [WQMBackupStore adoptLegacyBackups:legacy];
        });
    }
    [WQMHousekeeping runAtLaunch];
    if (WQMKeyStore.hasPendingKeyChange) {
        if (WQMKeyChange.canResumeWithoutAsking && [WQMLongOperationBanner tryClaimQuietOperation]) {
            [WQMKeyChange changeKeyWithContext:nil progress:nil completion:^(BOOL changed, NSUInteger skipped, NSError *error) {
                [WQMLongOperationBanner.shared releaseQuietOperation];
            }];
        }
    } else if (WQMRestoreService.hasCompletedRestoresToFinishAtLaunch
               && [WQMLongOperationBanner tryClaimQuietOperation]) {
        [WQMRestoreService finishCompletedRestoresAtLaunchWithCompletion:^{
            [WQMLongOperationBanner.shared releaseQuietOperation];
        }];
    }
    [WQMKeyChange removeSupersededWraps];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        [WQMEncryptedBackupReader adoptUnregisteredBackupsWithDeviceKey:nil];
    });
    [self applyBackupRetentionPolicy];
}

- (void)applyBackupRetentionPolicy
{
    NSInteger limit = WQMBackupRetentionLimit();
    if (limit <= 0) return;
    NSSet<NSString *> *protectedPaths = [NSSet setWithArray:[WQMRestoreService pendingRecoveryBackupPaths]];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        NSUInteger removed = [WQMStorageService pruneBackupsKeeping:(NSUInteger)limit
                                                         excluding:protectedPaths
                                                      deletedBytes:NULL];
        if (!removed) return;
        dispatch_async(dispatch_get_main_queue(), ^{
            [NSNotificationCenter.defaultCenter postNotificationName:WQMBackupStoreDidChangeNotification
                                                             object:nil];
        });
    });
}

@end
