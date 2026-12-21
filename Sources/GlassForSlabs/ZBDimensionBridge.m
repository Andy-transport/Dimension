//
//  ZBDimensionBridge.m
//  直板也要玻璃（GlassForSlabs）融入 Dimension 的沙盒访问适配层。
//
//  路由与缓存语义对齐上游 IoSBosed/ISBBridge + ISBEscapeProvider：
//  归一化 → 缓存命中 → 祖先授权复用 → 按通道依次尝试且每步做
//  openable 校验。区别只在底层实现换成 Dimension 现有通道：
//    * hotd0g：hd_grant_path（Dimension Hotd0gShim，内部已含
//      fid / photos / bookmark 三条路由），不再单独拆 photos/fid；
//    * worse_query：Dimension Sources/Access/worse_query（Gestalt
//      工具同一份），不再带上游 worse_query_legacy 副本。
//

#import "ZBDimensionBridge.h"
#import "ZBBackend.h"      // ZBDebugLog / ZBNormalizePath / entitledAppGroups
#import "Hotd0gShim.h"     // Dimension 现有 hotd0g 通道
#import "worse_query.h"    // Dimension 现有 worse_query
#import <fcntl.h>
#import <unistd.h>
#import <sys/stat.h>

extern int sandbox_extension_release(int64_t handle);

/// 与上游 ISBPathIsOpenable 一致：能以只读打开（文件或目录）即视为授权生效。
static BOOL ZBPathIsOpenable(NSString *path) {
    int fd = open(path.fileSystemRepresentation, O_RDONLY | O_CLOEXEC);
    if (fd >= 0) { close(fd); return YES; }
    struct stat st;
    if (lstat(path.fileSystemRepresentation, &st) == 0 && S_ISDIR(st.st_mode)) {
        fd = open(path.fileSystemRepresentation, O_RDONLY | O_DIRECTORY | O_CLOEXEC);
        if (fd >= 0) { close(fd); return YES; }
    }
    return NO;
}

@implementation ZBDimensionBridge {
    id _cacheToken;
    NSMutableDictionary<NSString *, NSNumber *> *_grantCache;
    NSMutableArray<NSString *> *_grantedPaths;
    NSString *_lastRoute;
}

+ (instancetype)shared {
    static ZBDimensionBridge *inst;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ inst = [ZBDimensionBridge new]; });
    return inst;
}

- (instancetype)init {
    if ((self = [super init])) {
        _cacheToken = [NSObject new];
        _grantCache = [NSMutableDictionary dictionary];
        _grantedPaths = [NSMutableArray array];
    }
    return self;
}

#pragma mark - 通道

/// hotd0g 通道：Dimension hd_grant_path 已按路径选 fid/photos/bookmark。
- (int64_t)grantViaHotd0g:(NSString *)path {
    NSDictionary *r = hd_grant_path(path);
    if ([r[@"ok"] boolValue]) {
        int64_t h = [r[@"handle"] longLongValue];
        if (ZBPathIsOpenable(path)) {
            ZBDebugLog(@"route=hotd0g path=%@ handle=%lld", path, (long long)h);
            // 个别已授权路径可能不回句柄；用 0 作成功哨兵，调用方只判 <0。
            return h >= 0 ? h : 0;
        }
        ZBDebugLog(@"hotd0g granted but path not openable path=%@，继续尝试", path);
        if (h >= 0) sandbox_extension_release(h);
    } else {
        NSString *detail = r[@"detail"] ?: r[@"stage"] ?: @"?";
        NSString *hint = [detail rangeOfString:@"carrier"].location != NSNotFound
            ? @"（需开启 iCloud 云盘：设置 → Apple 账户 → iCloud → iCloud 云盘）" : @"";
        ZBDebugLog(@"hotd0g refused path=%@ (%@)%@", path, detail, hint);
    }
    return -1;
}

/// 手动覆盖组（微信实验室 wclab.appGroupOverride）最先，wcduoglass 次之，
/// 其余随后（与上游 candidateGroups 顺序一致）。
- (NSArray<NSString *> *)candidateGroups {
    NSMutableArray<NSString *> *out = [NSMutableArray array];
    NSString *override = [[NSUserDefaults.standardUserDefaults stringForKey:@"wclab.appGroupOverride"]
        stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (override.length) [out addObject:override];
    NSArray<NSString *> *groups = [ZBBackend.shared entitledAppGroups];
    for (NSString *g in groups) {
        if ([g rangeOfString:@"wcduoglass" options:NSCaseInsensitiveSearch].location != NSNotFound &&
            ![out containsObject:g])
            [out addObject:g];
    }
    for (NSString *g in groups) {
        if (![out containsObject:g]) [out addObject:g];
    }
    return out;
}

/// worse_query 回退通道（Dimension 现有实现，需可用 App Group）。
- (int64_t)grantViaWorseQuery:(NSString *)path {
    for (NSString *group in [self candidateGroups]) {
        for (int alt = 0; alt <= 1; alt++) {
            int64_t h = worse_query(path, group, alt != 0, false);
            if (h >= 0) {
                if (ZBPathIsOpenable(path)) {
                    ZBDebugLog(@"route=worse_query group=%@ alt=%d path=%@ handle=%lld",
                               group, alt, path, (long long)h);
                    return h;
                }
                ZBDebugLog(@"worse_query handle=%lld 但无法打开 path=%@，继续尝试",
                           (long long)h, path);
                worse_query_release(h);
            } else {
                ZBDebugLog(@"worse_query failed group=%@ alt=%d path=%@ ret=%lld",
                           group, alt, path, (long long)h);
            }
        }
    }
    return -1;
}

#pragma mark - 授权

- (int64_t)grantAccess:(NSString *)rawPath {
    NSString *path = ZBNormalizePath(rawPath);
    if (path.length == 0) return -1;

    @synchronized (_cacheToken) {
        NSNumber *cached = _grantCache[path];
        if (cached) return cached.longLongValue;
        // 已有祖先目录授权（扩展覆盖整棵子树）时直接复用。
        for (NSInteger i = (NSInteger)_grantedPaths.count - 1; i >= 0; i--) {
            NSString *granted = _grantedPaths[(NSUInteger)i];
            NSString *prefix = [granted hasSuffix:@"/"] ? granted
                                                         : [granted stringByAppendingString:@"/"];
            if ([path isEqualToString:granted] || [path hasPrefix:prefix]) {
                NSNumber *h = _grantCache[granted];
                if (h && h.longLongValue >= 0) return h.longLongValue;
            }
        }

        BOOL worseQueryOnly = [self isWorseQueryOnly];
        if (worseQueryOnly) ZBDebugLog(@"route mode=worse_query-only path=%@", path);

        int64_t handle = -1;
        NSString *route = nil;
        if (!worseQueryOnly) {
            handle = [self grantViaHotd0g:path];
            if (handle >= 0) route = @"hotd0g";
        }
        if (handle < 0) {
            handle = [self grantViaWorseQuery:path];
            if (handle >= 0) route = @"worse_query";
        }
        if (handle >= 0) {
            _grantCache[path] = @(handle);
            [_grantedPaths addObject:path];
            _lastRoute = [route copy];
            return handle;
        }
        ZBDebugLog(@"grant failed path=%@", path);
        return -1;
    }
}

- (BOOL)isWorseQueryOnly {
    return [NSUserDefaults.standardUserDefaults boolForKey:@"ZBPreferWorseQuery"];
}

- (NSString *)lastRoute {
    @synchronized (_cacheToken) {
        return _lastRoute ?: @"none";
    }
}

- (void)resetGrantCache {
    NSMutableSet<NSNumber *> *seen = [NSMutableSet set];
    NSUInteger released = 0;
    @synchronized (_cacheToken) {
        for (NSString *p in _grantedPaths) {
            NSNumber *h = _grantCache[p];
            if (!h || h.longLongValue <= 0 || [seen containsObject:h]) continue;
            [seen addObject:h];
            if (sandbox_extension_release(h.longLongValue) == 0) released++;
        }
        [_grantCache removeAllObjects];
        [_grantedPaths removeAllObjects];
        _lastRoute = nil;
    }
    ZBDebugLog(@"grant cache cleared (handles=%lu released=%lu)",
               (unsigned long)seen.count, (unsigned long)released);
}

- (NSArray<NSDictionary<NSString *, id> *> *)grantedEntries {
    NSMutableArray<NSDictionary<NSString *, id> *> *out = [NSMutableArray array];
    @synchronized (_cacheToken) {
        for (NSString *p in _grantedPaths) {
            NSNumber *h = _grantCache[p];
            [out addObject:@{ @"path": p, @"handle": h ?: @(-1) }];
        }
    }
    return out;
}

#pragma mark - 探测

- (NSDictionary<NSString *, id> *)hotd0gPrereqStatus {
    NSDictionary *conn = hd_connect();
    BOOL xpc = [conn[@"ok"] boolValue];
    // 书签载体来自 iCloud 云盘目录；目录不存在即载体不可用（与上游
    // hd_prereq_status 的 carrier 判定等价口径，Dimension shim 未暴露
    // 该探测，这里用目录存在性近似，实际授权失败时日志会给出 carrier 提示）。
    NSString *cloudDocs = @"/private/var/mobile/Library/Mobile Documents/com~apple~CloudDocs";
    BOOL carrier = [[NSFileManager defaultManager] fileExistsAtPath:cloudDocs];
    NSString *error = @"";
    if (!xpc) {
        error = conn[@"detail"] ?: @"VoiceShortcuts 未响应";
    } else if (!carrier) {
        error = @"iCloud 云盘未开启或不可用（设置 → Apple 账户 → iCloud → iCloud 云盘）";
    }
    return @{ @"ok": @(xpc && carrier), @"xpc": @(xpc),
              @"carrier": @(carrier), @"error": error };
}

- (NSDictionary<NSString *, id> *)probeSandboxStatus {
    if ([self isWorseQueryOnly]) {
        NSArray<NSString *> *groups = [self candidateGroups];
        if (!groups.count) {
            return @{ @"ok": @NO, @"route": @"worse_query",
                      @"detail": @"当前签名不含 App Group" };
        }
        // 实测一次 worse_query 授权（成功后立即释放），避免在漏洞已修补
        // 的系统上误报已连接（与上游 probe 语义一致）。
        NSString *probeTarget = NSHomeDirectory();
        NSString *lastGroup = groups.firstObject;
        int64_t lastRet = -1;
        for (NSString *group in groups) {
            lastGroup = group;
            for (int alt = 0; alt <= 1; alt++) {
                int64_t h = worse_query(probeTarget, group, alt != 0, false);
                lastRet = h;
                if (h >= 0) {
                    worse_query_release(h);
                    ZBDebugLog(@"probe worse_query ok group=%@ alt=%d", group, alt);
                    return @{ @"ok": @YES, @"route": @"worse_query",
                              @"detail": [NSString stringWithFormat:
                                          @"group=%@ alt=%d（实测授权成功）", group, alt] };
                }
            }
        }
        BOOL groupAvailable = [[NSFileManager defaultManager]
            containerURLForSecurityApplicationGroupIdentifier:lastGroup] != nil;
        NSString *detail = groupAvailable
            ? [NSString stringWithFormat:@"group=%@ wqRet=%lld（worse_query 不可用，可能已被系统修补）",
               lastGroup, (long long)lastRet]
            : [NSString stringWithFormat:@"App Group 不可用：%@（wqRet=%lld）",
               lastGroup, (long long)lastRet];
        ZBDebugLog(@"probe worse_query failed: %@", detail);
        return @{ @"ok": @NO, @"route": @"worse_query", @"detail": detail };
    }
    NSDictionary *st = [self hotd0gPrereqStatus];
    BOOL ok = [st[@"ok"] boolValue];
    NSString *detail;
    if (ok) {
        detail = @"xpc=ok iCloud云盘=ok";
    } else if (![st[@"xpc"] boolValue]) {
        detail = [NSString stringWithFormat:@"VoiceShortcuts 未响应：%@",
                  [st[@"error"] length] ? st[@"error"] : @"连接失败"];
    } else {
        detail = [st[@"error"] length] ? st[@"error"] : @"iCloud 云盘未开启或不可用";
    }
    if (!ok) ZBDebugLog(@"probe hotd0g failed: %@", detail);
    return @{ @"ok": @(ok), @"route": @"hotd0g", @"detail": detail };
}

@end
