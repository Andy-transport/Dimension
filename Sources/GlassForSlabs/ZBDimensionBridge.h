//
//  ZBDimensionBridge.h
//  直板也要玻璃（GlassForSlabs）融入 Dimension 的沙盒访问适配层。
//
//  上游 GlassForSlabs 自带 hotd0g shim + worse_query_legacy + IoSBosed
//  路由层；Dimension 已有同一套 hotd0g 通道（Sources/Access/Hotd0gShim，
//  hd_grant_path 内部已按 Library=fid / Containers·Media=photos / 其余=
//  bookmark 路由）与 worse_query（MobileGestalt 工具在用），因此不引入
//  第二套逃逸实现，这里只做授权缓存、祖先复用与通道回退，接口对齐
//  上游 ISBBridge 中 ZBBackend 实际用到的部分。
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface ZBDimensionBridge : NSObject

+ (instancetype)shared;

/// 申请对 path 的访问，返回已消费的沙盒扩展句柄（>= 0 成功，-1 失败）。
/// hotd0g 优先、worse_query 回退；UserDefaults 键 ZBPreferWorseQuery
/// 为真时只走 worse_query（与上游降级开关一致）。句柄进程内缓存复用，
/// 已被祖先目录授权覆盖的子路径直接复用。可能阻塞数秒，后台线程调用。
- (int64_t)grantAccess:(NSString *)path;

/// 清空授权缓存并释放已持有的扩展句柄。
- (void)resetGrantCache;

/// YES 表示已降级为只用 worse_query。
- (BOOL)isWorseQueryOnly;
/// 最近一次成功授权命中的通道（hotd0g / worse_query / none）。
- (NSString *)lastRoute;
/// 已缓存的授权路径与句柄（诊断用）。
- (NSArray<NSDictionary<NSString *, id> *> *)grantedEntries;
/// 探测当前利用链连接状态；可能阻塞数秒，后台线程调用。
- (NSDictionary<NSString *, id> *)probeSandboxStatus;
/// hotd0g 前置条件（VoiceShortcuts XPC + iCloud 云盘载体目录）；
/// 可能阻塞数秒，后台线程调用。
- (NSDictionary<NSString *, id> *)hotd0gPrereqStatus;

@end

NS_ASSUME_NONNULL_END
