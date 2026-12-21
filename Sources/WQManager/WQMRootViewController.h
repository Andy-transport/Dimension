//
//  WQMRootViewController.h
//  Dimension 融入 WQManager（hseons/WQManager，GPL-3.0）的根控制器包装。
//
//  上游是独立 App：SceneDelegate 负责法律同意门、存储迁移准备、启动
//  housekeeping 与语言切换重建。融入 Dimension 后这些职责收敛到这里，
//  由工具页用 UIViewControllerRepresentable 嵌入；不引入上游
//  AppDelegate / SceneDelegate / main。
//

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface WQMRootViewController : UIViewController
@end

NS_ASSUME_NONNULL_END
