// LCHomeScreen 0.11.1 - LiveContainer にホーム画面 / アプリライブラリ / スイッチャーを追加する Tweak
// 本体プロセスでのみ動作する。
// 重要: 独自の UIWindow や子 ViewController は作らない。LiveContainer は
// 「最初のウィンドウの rootViewController」をアプリ窓の親にするため、別ウィンドウを
// 作ると UIViewControllerHierarchyInconsistency で落ちる。すべて UIView で載せる。
#import <UIKit/UIKit.h>
#import <AVFoundation/AVFoundation.h>
#import <PhotosUI/PhotosUI.h>
#import <LocalAuthentication/LocalAuthentication.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <dlfcn.h>
#import <notify.h>

#define UD NSUserDefaults.standardUserDefaults
static NSString *const kDock = @"LCHSDock";        // bundle フォルダ名の配列
static NSString *const kOrder = @"LCHSOrder";
static NSString *const kRemoved = @"LCHSRemoved";  // ホームから取り除いたもの
static NSString *const kBtn = @"LCHSButtonPos";
static NSString *const kForce = @"LCHSForceMultitask";
static NSString *const kHideDock = @"LCHSHideOfficialDock";
static NSString *const kMaxKey = @"LCLaunchMultitaskMaximized"; // LiveContainer 本体の設定キー
static NSString *const kGroups = @"LCHSGroups"; // フォルダID → {name, apps}
static NSString *const kPos = @"LCHSPositions"; // グリッドの大きさ("4x6") → {項目ID: "ページ,行,列"}
static NSString *const kVideo = @"LCHSVideo";   // Documents 内の動画壁紙のファイル名
static NSString *const kPad = @"LCHSBottomPad3"; // アプリに伝える下の余白の増減
static NSString *const kSettingsID = @"@settings";
static NSString *const kMultiKey = @"LCLaunchInMultitaskMode"; // LiveContainer 本体の設定キー
static NSString *const kLang = @"LCHSLanguage";      // @"ja" / @"en" / @"zh-Hans"(未設定ならシステム言語)
static NSString *const kBarOffset = @"LCHSBarOffset"; // 下部バーのオフセット(pt、正で上へ)
static NSString *const kLaunchHome = @"LCHSLaunchToHome"; // 起動時に独自ホームを開く
static NSString *const kLangChanged = @"LCHSLanguageChanged";
static NSString *const kBarChanged = @"LCHSBarOffsetChanged";

static NSString *LCHSLanguage(void) {
    NSString *v = [UD stringForKey:kLang];
    if ([@[@"ja", @"en", @"zh-Hans"] containsObject:v]) return v;
    NSString *sys = NSLocale.preferredLanguages.firstObject.lowercaseString ?: @"";
    if ([sys hasPrefix:@"zh"]) return @"zh-Hans";
    if ([sys hasPrefix:@"en"]) return @"en";
    return @"ja";
}
static NSString *LCHSLanguageName(void) {
    return @{@"ja": @"日本語", @"en": @"English", @"zh-Hans": @"简体中文"}[LCHSLanguage()];
}
static NSString *LCHSLocaleID(void) {
    return @{@"ja": @"ja_JP", @"en": @"en_US", @"zh-Hans": @"zh_CN"}[LCHSLanguage()];
}
// 日本語の原文をキーに引く。訳が無いものは原文のまま出す
static NSString *LCHSLocalize(NSString *ja) {
    static NSDictionary *en, *zh;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        en = @{
            @"ゲーム": @"Games", @"ソーシャル": @"Social", @"エンターテインメント": @"Entertainment",
            @"クリエイティビティ": @"Creativity", @"仕事効率化とファイナンス": @"Productivity & Finance",
            @"情報と読書": @"Information & Reading", @"ユーティリティ": @"Utilities", @"旅行": @"Travel",
            @"ショッピングとライフ": @"Shopping & Lifestyle", @"その他": @"Other",
            @"ホームから削除": @"Remove from Home", @"時計": @"Clock", @"カレンダー": @"Calendar",
            @"バッテリー": @"Battery", @"ストレージ": @"Storage", @"写真": @"Photos",
            @"M月d日(E)": @"MMM d (E)", @"yyyy年M月": @"MMMM yyyy",
            @"充電中": @"Charging", @"満充電": @"Fully Charged", @"バッテリー駆動": @"On Battery",
            @"空き / 全%.0fGB": @"%.0fGB free", @"タップして選ぶ": @"Tap to choose",
            @"削除": @"Delete", @"不明": @"Unknown", @"未作成": @"Not created",
            @"Bundle ID: %@\nバージョン: %@ (%@)\n最小iOS: %@\nデータUUID: %@\nフォルダ: %@\nカテゴリ: %@":
                @"Bundle ID: %@\nVersion: %@ (%@)\nMinimum iOS: %@\nData UUID: %@\nFolder: %@\nCategory: %@",
            @"Bundle ID をコピー": @"Copy Bundle ID", @"すべてコピー": @"Copy All", @"閉じる": @"Close",
            @"ホーム設定": @"Home Settings", @"完了": @"Done",
            @"🔍 アプリライブラリ": @"🔍 App Library", @"ウィジェットや IPA を追加": @"Add Widget or IPA",
            @"アプリの起動と表示": @"App Launch & Display", @"すべてマルチタスクで開く": @"Open All in Multitasking",
            @"最大化して開く": @"Open Maximized", @"Dock と上部バーを隠す": @"Hide Dock & Top Bar",
            @"アプリ下の余白": @"App Bottom Padding", @"詰める": @"Compact", @"標準": @"Standard", @"広め": @"Roomy",
            @"アプリの下のメニューの位置を調整します。": @"Adjusts the position of the app's bottom menus.",
            @"ホーム画面": @"Home Screen", @"起動時にこの画面を開く": @"Open This Screen on Launch",
            @"次回 LiveContainer を起動した時に、このホーム画面から始まります。": @"LiveContainer will start on this home screen next time it launches.",
            @"ホーム画面を編集": @"Edit Home Screen",
            @"ウィジェットを追加": @"Add Widget", @"削除したアプリを戻す": @"Restore Removed Apps",
            @"壁紙": @"Wallpaper",
            @"動画は音なしでループし、つなぎ目は1秒ずつフェードします。": @"Videos loop silently with a 1-second crossfade.",
            @"写真を選ぶ": @"Choose Photo", @"動画を選ぶ": @"Choose Video",
            @"標準の壁紙に戻す": @"Reset to Default Wallpaper",
            @"IPA をインポート": @"Import IPA", @"LiveContainer の画面を開く": @"Open LiveContainer",
            @"下部バーと言語": @"Bottom Bar & Language", @"下部バーのオフセット": @"Bottom Bar Offset",
            @"言語": @"Language",
            @"追加": @"Add", @"キャンセル": @"Cancel", @"フォルダ": @"Folder", @"フォルダ名": @"Folder Name",
            @"保存": @"Save", @"フォルダに入れる": @"Add to Folder", @"新規フォルダ": @"New Folder",
            @"一緒に入れるアプリ": @"App to Add Together", @"サイズを変更": @"Change Size",
            @"ウィジェットを削除": @"Delete Widget", @"名前を変更": @"Rename",
            @"フォルダを解除": @"Ungroup Folder", @"アプリ情報 (Bundle ID)": @"App Info (Bundle ID)",
            @"ホーム画面から削除": @"Remove from Home Screen", @"署名に失敗しました": @"Signing failed",
            @"%@ を開く": @"Open %@", @"失敗しました": @"Failed", @"最近追加した項目": @"Recently Added",
            @"%@をすべて表示": @"Show all %@", @"フォルダ名を変更": @"Rename Folder",
            @"フォルダから出す": @"Remove from Folder", @"ホーム画面に追加": @"Add to Home Screen",
            @"Dock に追加": @"Add to Dock", @"動画の壁紙": @"Video Wallpaper",
            @"写真ライブラリから": @"From Photo Library", @"ファイルから": @"From Files",
            @"動画を読み込めませんでした": @"Could not load the video",
            @"戻る": @"Back", @"ホーム": @"Home", @"アプリスイッチャー": @"App Switcher",
            @"独自ホームに切り替え": @"Switch to Custom Home",
            @"起動中のアプリはありません": @"No running apps",
        };
        zh = @{
            @"ゲーム": @"游戏", @"ソーシャル": @"社交", @"エンターテインメント": @"娱乐",
            @"クリエイティビティ": @"创意", @"仕事効率化とファイナンス": @"效率与财务",
            @"情報と読書": @"信息与阅读", @"ユーティリティ": @"实用工具", @"旅行": @"旅行",
            @"ショッピングとライフ": @"购物与生活", @"その他": @"其他",
            @"ホームから削除": @"从主屏幕移除", @"時計": @"时钟", @"カレンダー": @"日历",
            @"バッテリー": @"电池", @"ストレージ": @"存储空间", @"写真": @"照片",
            @"M月d日(E)": @"M月d日(E)", @"yyyy年M月": @"yyyy年M月",
            @"充電中": @"充电中", @"満充電": @"已充满", @"バッテリー駆動": @"电池供电",
            @"空き / 全%.0fGB": @"可用 %.0fGB", @"タップして選ぶ": @"点按选择",
            @"削除": @"删除", @"不明": @"未知", @"未作成": @"未创建",
            @"Bundle ID: %@\nバージョン: %@ (%@)\n最小iOS: %@\nデータUUID: %@\nフォルダ: %@\nカテゴリ: %@":
                @"Bundle ID: %@\n版本: %@ (%@)\n最低 iOS: %@\n数据 UUID: %@\n文件夹: %@\n类别: %@",
            @"Bundle ID をコピー": @"复制 Bundle ID", @"すべてコピー": @"全部复制", @"閉じる": @"关闭",
            @"ホーム設定": @"主屏幕设置", @"完了": @"完成",
            @"🔍 アプリライブラリ": @"🔍 App 资源库", @"ウィジェットや IPA を追加": @"添加小组件或 IPA",
            @"アプリの起動と表示": @"应用启动与显示", @"すべてマルチタスクで開く": @"全部以多任务打开",
            @"最大化して開く": @"最大化打开", @"Dock と上部バーを隠す": @"隐藏 Dock 与顶部栏",
            @"アプリ下の余白": @"应用底部间距", @"詰める": @"紧凑", @"標準": @"标准", @"広め": @"宽松",
            @"アプリの下のメニューの位置を調整します。": @"调整应用底部菜单的位置。",
            @"ホーム画面": @"主屏幕", @"起動時にこの画面を開く": @"启动时打开此画面",
            @"次回 LiveContainer を起動した時に、このホーム画面から始まります。": @"下次启动 LiveContainer 时将直接进入此主屏幕。",
            @"ホーム画面を編集": @"编辑主屏幕",
            @"ウィジェットを追加": @"添加小组件", @"削除したアプリを戻す": @"恢复已移除的应用",
            @"壁紙": @"壁纸",
            @"動画は音なしでループし、つなぎ目は1秒ずつフェードします。": @"视频将静音循环，衔接处以 1 秒淡入淡出。",
            @"写真を選ぶ": @"选择照片", @"動画を選ぶ": @"选择视频",
            @"標準の壁紙に戻す": @"恢复默认壁纸",
            @"IPA をインポート": @"导入 IPA", @"LiveContainer の画面を開く": @"打开 LiveContainer",
            @"下部バーと言語": @"底部栏与语言", @"下部バーのオフセット": @"底部栏偏移",
            @"言語": @"语言",
            @"追加": @"添加", @"キャンセル": @"取消", @"フォルダ": @"文件夹", @"フォルダ名": @"文件夹名称",
            @"保存": @"存储", @"フォルダに入れる": @"加入文件夹", @"新規フォルダ": @"新建文件夹",
            @"一緒に入れるアプリ": @"要一起加入的应用", @"サイズを変更": @"更改大小",
            @"ウィジェットを削除": @"删除小组件", @"名前を変更": @"重命名",
            @"フォルダを解除": @"解散文件夹", @"アプリ情報 (Bundle ID)": @"应用信息 (Bundle ID)",
            @"ホーム画面から削除": @"从主屏幕移除", @"署名に失敗しました": @"签名失败",
            @"%@ を開く": @"打开 %@", @"失敗しました": @"失败", @"最近追加した項目": @"最近添加",
            @"%@をすべて表示": @"显示全部 %@", @"フォルダ名を変更": @"重命名文件夹",
            @"フォルダから出す": @"移出文件夹", @"ホーム画面に追加": @"添加到主屏幕",
            @"Dock に追加": @"添加到 Dock", @"動画の壁紙": @"视频壁纸",
            @"写真ライブラリから": @"从照片图库", @"ファイルから": @"从文件",
            @"動画を読み込めませんでした": @"无法加载视频",
            @"戻る": @"返回", @"ホーム": @"主屏幕", @"アプリスイッチャー": @"应用切换器",
            @"独自ホームに切り替え": @"切换到自定义主屏幕",
            @"起動中のアプリはありません": @"没有正在运行的应用",
        };
    });
    NSString *lang = LCHSLanguage();
    if ([lang isEqualToString:@"en"]) return en[ja] ?: ja;
    if ([lang isEqualToString:@"zh-Hans"]) return zh[ja] ?: ja;
    return ja;
}
#define L(x) LCHSLocalize(x)

@interface NSObject (LCHSPrivate)
+ (NSURL *)appGroupPath;
+ (instancetype)shared;
+ (UIImage *)generateIconForBundleURL:(NSURL *)url style:(NSInteger)style hasBorder:(BOOL)border;
- (UIView *)windowHostingView;
- (id)_viewDelegate;
- (void)closeWindow;
- (void)minimizeWindow;
- (void)unminimizeWindowPiP;
- (void)maximizeWindow;
- (void)removeRunningApp:(NSString *)uuid;
- (instancetype)initWithBundlePath:(NSString *)path;
- (void)notifyDockCollapseChanged;
- (void)updateSettingsWithBlock:(void (^)(id settings))block;
- (void)patchExecAndSignIfNeedWithCompletionHandler:(void (^)(BOOL, NSString *))done progressHandler:(void (^)(NSProgress *))progress forceSign:(BOOL)force;
+ (void)launchMultitaskGuestApp:(NSString *)name completionHandler:(void (^)(NSNumber *, NSError *))done;
@end

static NSString *LCHSDocs(void) {
    return NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
}

// ボタンは画面の一番下に置く。インジケータがある端末でも、その分を丸ごと持ち上げず少し高くするだけ
static CGFloat LCHSBarHeight(UIWindow *w) { return w.safeAreaInsets.bottom > 0 ? 46 : 42; }
static NSInteger LCHSBarOffsetValue(void) { return MAX(-20, MIN(40, [UD integerForKey:kBarOffset])); }
// バーが占める高さ(オフセット込み)。ホーム/設定/スイッチャー/最大化窓はこの上で終わる
static CGFloat LCHSBarReserved(UIWindow *w) { return MAX(16, LCHSBarHeight(w) + LCHSBarOffsetValue()); }

static UIViewController *LCHSTopVC(UIView *v) {
    UIViewController *c = v.window.rootViewController;
    while (c.presentedViewController) c = c.presentedViewController;
    return c;
}

// 窓はバーの上で終わる。アプリに伝える下側セーフエリアは端末本来の値(+増減)にして、
// 「少し短い普通の端末」に見せる。0 だと下のタブバーが欠けるアプリがある
static CGFloat LCHSAppInset(UIWindow *w) { return MAX(0, w.safeAreaInsets.bottom + [UD integerForKey:kPad]); }

// LiveContainer は画面の形から出したセーフエリアをアプリへ送る(バーを知らない)。その直前に下側だけ差し替える。
// 本体が同じメソッドを差し替えるより先に入れること(後から入れると本体の値で上書きされる)
static void LCHSHookScene(void) {
    static BOOL done;
    Method m = class_getInstanceMethod(NSClassFromString(@"FBScene"), NSSelectorFromString(@"_performUpdateWithoutActivation:"));
    if (done || !m) return;
    done = YES;
    void (*orig)(id, SEL, id) = (void *)method_getImplementation(m);
    method_setImplementation(m, imp_implementationWithBlock(^(id scene, void (^block)(id, id)) {
        void (^wrapped)(id, id) = ^(id settings, id context) {
            block(settings, context);
            @try {
                UIView *view = [[scene valueForKey:@"delegate"] valueForKey:@"sceneView"];
                Class cls = NSClassFromString(@"DecoratedAppSceneViewController");
                UIResponder *vc = view;
                while (vc && ![vc isKindOfClass:cls]) vc = vc.nextResponder;
                UIWindow *w = view.window;
                if (!vc || !w || w.bounds.size.width > w.bounds.size.height || ![[vc valueForKey:@"isMaximized"] boolValue]) return;
                CGFloat k = view.transform.d > 0 ? view.transform.d : 1;
                for (NSString *key in @[@"safeAreaEdgeInsets", @"safeAreaInsetsPortrait"]) {
                    if (![settings respondsToSelector:NSSelectorFromString(key)]) continue;
                    UIEdgeInsets i = [[settings valueForKey:key] UIEdgeInsetsValue];
                    i.bottom = LCHSAppInset(w) / k;
                    [settings setValue:[NSValue valueWithUIEdgeInsets:i] forKey:key];
                }
            } @catch (NSException *e) {}
        };
        orig(scene, NSSelectorFromString(@"_performUpdateWithoutActivation:"), block ? wrapped : block);
    }));
}

#pragma mark - App list

static UIImage *LCHSGearIcon(void) {
    static UIImage *img;
    if (img) return img;
    CGRect r = CGRectMake(0, 0, 120, 120);
    img = [[[UIGraphicsImageRenderer alloc] initWithSize:r.size] imageWithActions:^(UIGraphicsImageRendererContext *c) {
        [[UIColor colorWithWhite:0.45 alpha:1] setFill];
        [c fillRect:r];
        UIImage *g = [[UIImage systemImageNamed:@"gearshape.fill" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:64]]
                      imageWithTintColor:UIColor.whiteColor renderingMode:UIImageRenderingModeAlwaysOriginal];
        [g drawAtPoint:CGPointMake(60 - g.size.width / 2, 60 - g.size.height / 2)];
    }];
    return img;
}

@interface LCHSApp : NSObject
@property NSString *folder, *path, *name, *category;
@property NSDate *added;
@property BOOL locked;
@property UIImage *custom; // フォルダ用の合成アイコン
@end
@implementation LCHSApp
- (UIImage *)icon {
    static NSCache *cache;
    if (!cache) cache = [NSCache new];
    if (self.custom) return self.custom;
    if ([self.folder isEqualToString:kSettingsID]) return LCHSGearIcon();
    UIImage *img = [cache objectForKey:self.path];
    if (img) return img;
    // LCAppIconLight.png は白い縁取り付きで保存されているので、縁なしで作り直す
    SEL sel = @selector(generateIconForBundleURL:style:hasBorder:);
    if ([UIImage respondsToSelector:sel])
        img = [(id)UIImage.class generateIconForBundleURL:[NSURL fileURLWithPath:self.path] style:0 hasBorder:NO];
    if (!img) img = [UIImage imageWithContentsOfFile:[self.path stringByAppendingPathComponent:@"LCAppIconLight.png"]];
    if (!img) img = [UIImage systemImageNamed:@"app.fill"];
    [cache setObject:img forKey:self.path];
    return img;
}
@end

static NSString *LCHSCategory(NSDictionary *info) {
    NSString *c = [info[@"LSApplicationCategoryType"] description].lowercaseString ?: @"";
    NSString *b = [info[@"CFBundleIdentifier"] description].lowercaseString ?: @"";
    NSArray *table = @[
        @[L(@"ゲーム"), @[@"games"]],
        @[L(@"ソーシャル"), @[@"social", @"twitter", @"tweetie", @"line", @"discord", @"telegram", @"instagram", @"reddit", @"simplex", @"session"]],
        @[L(@"エンターテインメント"), @[@"entertainment", @"music", @"youtube", @"netflix", @"spotify"]],
        @[L(@"クリエイティビティ"), @[@"photo", @"video", @"graphics"]],
        @[L(@"仕事効率化とファイナンス"), @[@"productivity", @"finance", @"business"]],
        @[L(@"情報と読書"), @[@"news", @"books", @"reference", @"education"]],
        @[L(@"ユーティリティ"), @[@"utilities", @"developer", @"browser", @"firefox", @"filza"]],
        @[L(@"旅行"), @[@"travel", @"navigation", @"weather"]],
        @[L(@"ショッピングとライフ"), @[@"shopping", @"food", @"lifestyle", @"health", @"sports"]],
    ];
    // まず Info.plist のカテゴリ、無ければ bundle ID から推測
    for (NSString *s in @[c, b]) {
        if (!s.length) continue;
        for (NSArray *row in table)
            for (NSString *k in row[1]) {
                if ([k isEqualToString:@"line"]) { if ([s isEqualToString:@"jp.naver.line"]) return row[0]; }
                else if ([s containsString:k]) return row[0];
            }
    }
    return L(@"その他");
}

static NSArray<LCHSApp *> *LCHSScanApps(void) {
    NSFileManager *fm = NSFileManager.defaultManager;
    NSMutableArray *roots = [NSMutableArray arrayWithObject:[LCHSDocs() stringByAppendingPathComponent:@"Applications"]];
    Class shared = NSClassFromString(@"LCSharedUtils");
    if ([shared respondsToSelector:@selector(appGroupPath)]) {
        NSURL *g = [shared appGroupPath];
        if (g) [roots addObject:[g.path stringByAppendingPathComponent:@"LiveContainer/Applications"]];
    }
    NSMutableDictionary *found = [NSMutableDictionary dictionary];
    for (NSString *root in roots) {
        for (NSString *folder in [fm contentsOfDirectoryAtPath:root error:nil]) {
            if (![folder.pathExtension isEqualToString:@"app"] || found[folder]) continue;
            NSString *path = [root stringByAppendingPathComponent:folder];
            NSDictionary *info = [NSDictionary dictionaryWithContentsOfFile:[path stringByAppendingPathComponent:@"Info.plist"]];
            if (!info) continue;
            NSDictionary *lc = [NSDictionary dictionaryWithContentsOfFile:[path stringByAppendingPathComponent:@"LCAppInfo.plist"]];
            if ([lc[@"isHidden"] boolValue]) continue;
            LCHSApp *a = [LCHSApp new];
            a.folder = folder;
            a.path = path;
            a.locked = [lc[@"isLocked"] boolValue];
            a.name = info[@"CFBundleDisplayName"] ?: info[@"CFBundleName"] ?: folder.stringByDeletingPathExtension;
            a.category = LCHSCategory(info);
            a.added = [fm attributesOfItemAtPath:path error:nil].fileCreationDate ?: NSDate.distantPast;
            found[folder] = a;
        }
    }
    return [found.allValues sortedArrayUsingComparator:^NSComparisonResult(LCHSApp *a, LCHSApp *b) {
        return [a.name localizedStandardCompare:b.name];
    }];
}

#pragma mark - Items

@interface LCHSItem : UIControl
@property NSString *itemID;
@property UIButton *minus;
- (void)setEditing:(BOOL)on removable:(BOOL)removable;
@end
@implementation LCHSItem
- (BOOL)pointInside:(CGPoint)p withEvent:(UIEvent *)e {
    if (_minus && !_minus.hidden && CGRectContainsPoint(_minus.frame, p)) return YES;
    return [super pointInside:p withEvent:e];
}
static void LCHSJiggle(UIView *v, BOOL on, CGFloat angle) {
    if (!on) { [v.layer removeAnimationForKey:@"jiggle"]; return; }
    if ([v.layer animationForKey:@"jiggle"]) return; // 付け直すと揺れが止まって見える
    CGFloat sign = arc4random() % 2 ? 1 : -1;
    CAKeyframeAnimation *rot = [CAKeyframeAnimation animationWithKeyPath:@"transform.rotation.z"];
    rot.values = @[@(-angle * sign), @(angle * sign), @(-angle * sign)];
    rot.duration = 0.25 + (arc4random() % 5) / 100.0;
    CAKeyframeAnimation *move = [CAKeyframeAnimation animationWithKeyPath:@"transform.translation"];
    move.values = @[[NSValue valueWithCGSize:CGSizeMake(-0.8, 0)], [NSValue valueWithCGSize:CGSizeMake(0.4, 1.0)],
                    [NSValue valueWithCGSize:CGSizeMake(0.8, -0.4)], [NSValue valueWithCGSize:CGSizeMake(-0.8, 0)]];
    move.duration = 0.3 + (arc4random() % 7) / 100.0;
    for (CAKeyframeAnimation *a in @[rot, move]) { a.repeatCount = HUGE_VALF; a.removedOnCompletion = NO; a.timeOffset = (arc4random() % 30) / 100.0; }
    [v.layer addAnimation:rot forKey:@"jiggle"];
    [v.layer addAnimation:move forKey:@"jiggleMove"];
}
- (void)setEditing:(BOOL)on removable:(BOOL)removable {
    _minus.hidden = !(on && removable);
    if (!on) [self.layer removeAnimationForKey:@"jiggleMove"];
    LCHSJiggle(self, on, self.bounds.size.width > 140 ? 0.012 : 0.04);
}
- (void)addMinusTarget:(id)t action:(SEL)a {
    _minus = [UIButton buttonWithType:UIButtonTypeSystem];
    [_minus setImage:[UIImage systemImageNamed:@"minus.circle.fill"] forState:UIControlStateNormal];
    _minus.tintColor = [UIColor colorWithWhite:0.9 alpha:1];
    _minus.accessibilityLabel = L(@"ホームから削除");
    _minus.hidden = YES;
    [_minus addTarget:t action:a forControlEvents:UIControlEventTouchUpInside];
    [self addSubview:_minus];
}
@end

@interface LCHSIcon : LCHSItem
@property LCHSApp *app;
@property UIImageView *image;
@property UILabel *label;
@property CGFloat side;
@end
@implementation LCHSIcon
- (instancetype)initWithApp:(LCHSApp *)app {
    self = [super initWithFrame:CGRectZero];
    _app = app;
    self.itemID = app.folder;
    _side = 62;
    _image = [[UIImageView alloc] initWithImage:app.icon];
    _image.contentMode = UIViewContentModeScaleAspectFill;
    _image.clipsToBounds = YES;
    _image.layer.cornerCurve = kCACornerCurveContinuous;
    [self addSubview:_image];
    _label = [UILabel new];
    _label.text = app.locked ? [@"🔒 " stringByAppendingString:app.name] : app.name;
    _label.font = [UIFont systemFontOfSize:12 weight:UIFontWeightMedium];
    _label.textColor = UIColor.whiteColor;
    _label.textAlignment = NSTextAlignmentCenter;
    _label.layer.shadowOpacity = 0.7;
    _label.layer.shadowRadius = 2;
    _label.layer.shadowOffset = CGSizeMake(0, 1);
    [self addSubview:_label];
    self.isAccessibilityElement = YES;
    self.accessibilityLabel = app.name;
    self.accessibilityTraits = UIAccessibilityTraitButton;
    return self;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.bounds.size.width, s = MIN(self.side, w);
    _image.bounds = CGRectMake(0, 0, s, s); // 押し込み中は transform があるので frame は使わない
    _image.center = CGPointMake(w / 2, s / 2);
    _image.layer.cornerRadius = s * 0.225;
    _label.frame = CGRectMake(0, s + 5, w, 16);
    self.minus.frame = CGRectMake((w - s) / 2 - 10, -10, 28, 28);
}
- (void)setEditing:(BOOL)on removable:(BOOL)removable {
    [super setEditing:on removable:removable];
    self.isAccessibilityElement = !on;
}
- (void)setHighlighted:(BOOL)h {
    [super setHighlighted:h];
    [UIView animateWithDuration:h ? 0.1 : 0.35 delay:0 usingSpringWithDamping:h ? 1 : 0.5 initialSpringVelocity:0
                        options:UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState animations:^{
        self.image.transform = h ? CGAffineTransformMakeScale(0.86, 0.86) : CGAffineTransformIdentity;
        self.image.alpha = h ? 0.75 : 1;
    } completion:nil];
}
@end

static NSString *LCHSWidgetName(NSString *type) {
    return @{@"clock": L(@"時計"), @"date": L(@"カレンダー"), @"battery": L(@"バッテリー"), @"storage": L(@"ストレージ"), @"photo": L(@"写真")}[type] ?: type;
}

// ID は "@w:種類:サイズ(S/M):番号"
@interface LCHSWidget : LCHSItem
@property NSString *type;
@property BOOL medium;
- (void)refresh;
@end
@implementation LCHSWidget {
    UILabel *_title, *_main, *_sub;
    UIImageView *_photo;
    UIView *_box;
}
- (instancetype)initWithID:(NSString *)wid {
    self = [super initWithFrame:CGRectZero];
    self.itemID = wid;
    NSArray *p = [wid componentsSeparatedByString:@":"];
    _type = p.count > 2 ? p[1] : @"clock";
    _medium = p.count > 2 && [p[2] isEqualToString:@"M"];
    _box = [[UIView alloc] init];
    _box.userInteractionEnabled = NO;
    _box.backgroundColor = [UIColor colorWithWhite:0 alpha:0.42];
    _box.layer.cornerRadius = 24;
    _box.layer.cornerCurve = kCACornerCurveContinuous;
    _box.clipsToBounds = YES;
    [self addSubview:_box];
    _photo = [UIImageView new];
    _photo.contentMode = UIViewContentModeScaleAspectFill;
    [_box addSubview:_photo];
    _title = [UILabel new];
    _main = [UILabel new];
    _sub = [UILabel new];
    for (UILabel *l in @[_title, _main, _sub]) {
        l.textColor = UIColor.whiteColor;
        l.adjustsFontSizeToFitWidth = YES;
        l.minimumScaleFactor = 0.5;
        [_box addSubview:l];
    }
    _title.font = [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
    _main.font = [UIFont monospacedDigitSystemFontOfSize:44 weight:UIFontWeightLight];
    _sub.font = [UIFont systemFontOfSize:13 weight:UIFontWeightMedium];
    self.accessibilityLabel = LCHSWidgetName(_type);
    [self refresh];
    return self;
}
- (NSString *)photoPath { return [LCHSDocs() stringByAppendingPathComponent:@"LCHomeScreen-widgetphoto.jpg"]; }
- (void)refresh {
    self.accessibilityLabel = LCHSWidgetName(_type);
    NSDateFormatter *f = [NSDateFormatter new];
    f.locale = [NSLocale localeWithLocaleIdentifier:LCHSLocaleID()];
    _title.text = LCHSWidgetName(_type);
    if ([_type isEqualToString:@"clock"]) {
        f.dateFormat = @"H:mm"; _main.text = [f stringFromDate:NSDate.date];
        f.dateFormat = L(@"M月d日(E)"); _sub.text = [f stringFromDate:NSDate.date];
    } else if ([_type isEqualToString:@"date"]) {
        f.dateFormat = @"EEEE"; _title.text = [f stringFromDate:NSDate.date];
        f.dateFormat = @"d"; _main.text = [f stringFromDate:NSDate.date];
        f.dateFormat = L(@"yyyy年M月"); _sub.text = [f stringFromDate:NSDate.date];
    } else if ([_type isEqualToString:@"battery"]) {
        UIDevice *d = UIDevice.currentDevice;
        d.batteryMonitoringEnabled = YES;
        _main.text = d.batteryLevel < 0 ? @"--" : [NSString stringWithFormat:@"%d%%", (int)lroundf(d.batteryLevel * 100)];
        _sub.text = d.batteryState == UIDeviceBatteryStateCharging ? L(@"充電中") : d.batteryState == UIDeviceBatteryStateFull ? L(@"満充電") : L(@"バッテリー駆動");
    } else if ([_type isEqualToString:@"storage"]) {
        NSDictionary *a = [NSFileManager.defaultManager attributesOfFileSystemForPath:NSHomeDirectory() error:nil];
        double freeB = [a[NSFileSystemFreeSize] doubleValue], total = [a[NSFileSystemSize] doubleValue];
        _main.text = [NSString stringWithFormat:@"%.0fGB", freeB / 1e9];
        _sub.text = [NSString stringWithFormat:L(@"空き / 全%.0fGB"), total / 1e9];
    } else {
        if (!_photo.image) _photo.image = [UIImage imageWithContentsOfFile:self.photoPath];
        _title.text = _photo.image ? @"" : L(@"写真");
        _main.text = _photo.image ? @"" : @"＋";
        _sub.text = _photo.image ? @"" : L(@"タップして選ぶ");
    }
}
- (void)layoutSubviews {
    [super layoutSubviews];
    _box.frame = CGRectInset(self.bounds, 8, 6);
    CGSize s = _box.bounds.size;
    _photo.frame = _box.bounds;
    _title.frame = CGRectMake(14, 12, s.width - 28, 18);
    _main.frame = CGRectMake(14, s.height / 2 - 30, s.width - 28, 56);
    _sub.frame = CGRectMake(14, s.height - 32, s.width - 28, 18);
    self.minus.frame = CGRectMake(-4, -6, 30, 30);
}
@end

#pragma mark - Popup menu

@interface LCHSMenu : UIView
- (void)showIn:(UIView *)host near:(CGRect)anchor titles:(NSArray<NSString *> *)titles actions:(NSArray<void (^)(void)> *)actions;
@end
@implementation LCHSMenu
- (void)showIn:(UIView *)host near:(CGRect)a titles:(NSArray<NSString *> *)titles actions:(NSArray<void (^)(void)> *)actions {
    self.frame = host.bounds;
    self.backgroundColor = [UIColor colorWithWhite:0 alpha:0.25];
    self.accessibilityViewIsModal = YES;
    [self addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(removeFromSuperview)]];
    CGFloat w = 230, h = 46 * titles.count;
    CGFloat x = MAX(12, MIN(host.bounds.size.width - w - 12, CGRectGetMidX(a) - w / 2));
    CGFloat y = CGRectGetMaxY(a) + 8;
    if (y + h > host.bounds.size.height - 40) y = MAX(50, a.origin.y - h - 8);
    UIVisualEffectView *panel = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemMaterial]];
    panel.frame = CGRectMake(x, y, w, h);
    panel.layer.cornerRadius = 14;
    panel.clipsToBounds = YES;
    [self addSubview:panel];
    __weak typeof(self) me = self;
    for (NSInteger i = 0; i < (NSInteger)titles.count; i++) {
        UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
        b.frame = CGRectMake(0, 46 * i, w, 46);
        [b setTitle:titles[i] forState:UIControlStateNormal];
        b.tintColor = [titles[i] containsString:L(@"削除")] ? UIColor.systemRedColor : UIColor.labelColor;
        void (^act)(void) = actions[i];
        [b addAction:[UIAction actionWithHandler:^(UIAction *x) { [me removeFromSuperview]; act(); }] forControlEvents:UIControlEventTouchUpInside];
        [panel.contentView addSubview:b];
    }
    [host addSubview:self];
    self.alpha = 0;
    panel.transform = CGAffineTransformMakeScale(0.6, 0.6);
    [UIView animateWithDuration:0.3 delay:0 usingSpringWithDamping:0.75 initialSpringVelocity:0 options:UIViewAnimationOptionAllowUserInteraction animations:^{
        self.alpha = 1;
        panel.transform = CGAffineTransformIdentity;
    } completion:nil];
}
@end

static void LCHSShowInfo(LCHSApp *app, UIView *from) {
    NSDictionary *info = [NSDictionary dictionaryWithContentsOfFile:[app.path stringByAppendingPathComponent:@"Info.plist"]];
    NSDictionary *lc = [NSDictionary dictionaryWithContentsOfFile:[app.path stringByAppendingPathComponent:@"LCAppInfo.plist"]];
    NSString *bid = lc[@"LCOrignalBundleIdentifier"] ?: info[@"CFBundleIdentifier"] ?: L(@"不明");
    NSString *msg = [NSString stringWithFormat:L(@"Bundle ID: %@\nバージョン: %@ (%@)\n最小iOS: %@\nデータUUID: %@\nフォルダ: %@\nカテゴリ: %@"),
        bid, info[@"CFBundleShortVersionString"] ?: @"-", info[@"CFBundleVersion"] ?: @"-", info[@"MinimumOSVersion"] ?: @"-",
        lc[@"LCDataUUID"] ?: L(@"未作成"), app.folder, app.category];
    UIAlertController *al = [UIAlertController alertControllerWithTitle:app.name message:msg preferredStyle:UIAlertControllerStyleAlert];
    [al addAction:[UIAlertAction actionWithTitle:L(@"Bundle ID をコピー") style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) { UIPasteboard.generalPasteboard.string = bid; }]];
    [al addAction:[UIAlertAction actionWithTitle:L(@"すべてコピー") style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) { UIPasteboard.generalPasteboard.string = msg; }]];
    [al addAction:[UIAlertAction actionWithTitle:L(@"閉じる") style:UIAlertActionStyleCancel handler:nil]];
    [LCHSTopVC(from) presentViewController:al animated:YES completion:nil];
}

#pragma mark - Settings app

// 色つき角丸の中に白い記号(iOS の設定と同じ形)
static UIImage *LCHSBadge(NSString *symbol, UIColor *color) {
    CGRect r = CGRectMake(0, 0, 30, 30);
    return [[[UIGraphicsImageRenderer alloc] initWithSize:r.size] imageWithActions:^(UIGraphicsImageRendererContext *c) {
        [color setFill];
        [[UIBezierPath bezierPathWithRoundedRect:r cornerRadius:7] fill];
        UIImage *g = [[UIImage systemImageNamed:symbol withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:16 weight:UIImageSymbolWeightMedium]]
                      imageWithTintColor:UIColor.whiteColor renderingMode:UIImageRenderingModeAlwaysOriginal];
        CGFloat k = MIN(1, 22 / MAX(1, MAX(g.size.width, g.size.height)));
        [g drawInRect:CGRectMake(15 - g.size.width * k / 2, 15 - g.size.height * k / 2, g.size.width * k, g.size.height * k)];
    }];
}

@interface LCHSSettings : UIView <UITableViewDataSource, UITableViewDelegate>
// @{@"header", @"footer", @"rows": @[@[タイトル, 記号, 色, 設定キーかブロック, (右側の値を返すブロック)]]}
@property (copy) NSArray<NSDictionary *> *sections;
- (void)openFrom:(CGRect)rect in:(UIView *)host;
- (void)close;
- (void)reload;
- (void)refreshLanguage;
@end
@implementation LCHSSettings {
    UITableView *_table;
    UILabel *_navTitle, *_nameLabel;
    UIButton *_doneButton;
}
- (void)refreshLanguage {
    _nameLabel.text = L(@"ホーム設定");
    _navTitle.text = L(@"ホーム設定");
    [_doneButton setTitle:L(@"完了") forState:UIControlStateNormal];
    [self reload];
}
- (void)openFrom:(CGRect)rect in:(UIView *)host {
    CGRect full = host.bounds;
    full.size.height -= LCHSBarReserved((UIWindow *)host);
    self.frame = full;
    self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.backgroundColor = UIColor.systemGroupedBackgroundColor;
    self.clipsToBounds = YES;
    CGFloat top = host.safeAreaInsets.top, W = self.bounds.size.width;

    _table = [[UITableView alloc] initWithFrame:CGRectMake(0, top + 44, W, self.bounds.size.height - top - 44) style:UITableViewStyleInsetGrouped];
    _table.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _table.dataSource = self;
    _table.delegate = self;
    UIView *head = [[UIView alloc] initWithFrame:CGRectMake(0, 0, W, 150)];
    UIImageView *icon = [[UIImageView alloc] initWithImage:LCHSGearIcon()];
    icon.frame = CGRectMake((W - 72) / 2, 8, 72, 72);
    icon.layer.cornerRadius = 17;
    icon.layer.cornerCurve = kCACornerCurveContinuous;
    icon.clipsToBounds = YES;
    icon.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin;
    UILabel *name = [[UILabel alloc] initWithFrame:CGRectMake(0, 88, W, 34)];
    _nameLabel = name;
    name.text = L(@"ホーム設定");
    name.font = [UIFont systemFontOfSize:28 weight:UIFontWeightBold];
    name.textAlignment = NSTextAlignmentCenter;
    name.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    UILabel *sub = [[UILabel alloc] initWithFrame:CGRectMake(0, 122, W, 20)];
    sub.text = @"LCHomeScreen 0.11.1";
    sub.font = [UIFont systemFontOfSize:13];
    sub.textColor = UIColor.secondaryLabelColor;
    sub.textAlignment = NSTextAlignmentCenter;
    sub.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [head addSubview:icon];
    [head addSubview:name];
    [head addSubview:sub];
    _table.tableHeaderView = head;
    [self addSubview:_table];

    _navTitle = [[UILabel alloc] initWithFrame:CGRectMake(80, top, W - 160, 44)];
    _navTitle.text = L(@"ホーム設定");
    _navTitle.font = [UIFont systemFontOfSize:17 weight:UIFontWeightSemibold];
    _navTitle.textAlignment = NSTextAlignmentCenter;
    _navTitle.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _navTitle.alpha = 0; // 大きい見出しが隠れたら出す
    [self addSubview:_navTitle];
    UIButton *done = [UIButton buttonWithType:UIButtonTypeSystem];
    _doneButton = done;
    done.frame = CGRectMake(W - 72, top + 4, 60, 36);
    done.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
    [done setTitle:L(@"完了") forState:UIControlStateNormal];
    done.titleLabel.font = [UIFont systemFontOfSize:17 weight:UIFontWeightSemibold];
    [done addTarget:self action:@selector(close) forControlEvents:UIControlEventTouchUpInside];
    [self addSubview:done];

    [host addSubview:self];
    CGPoint c = self.center;
    self.transform = CGAffineTransformMakeScale(0.15, 0.15);
    self.center = CGPointMake(CGRectGetMidX(rect), CGRectGetMidY(rect));
    self.alpha = 0;
    self.layer.cornerRadius = 60;
    [UIView animateWithDuration:0.42 delay:0 usingSpringWithDamping:0.82 initialSpringVelocity:0 options:UIViewAnimationOptionAllowUserInteraction animations:^{
        self.transform = CGAffineTransformIdentity;
        self.center = c;
        self.alpha = 1;
        self.layer.cornerRadius = 0;
    } completion:nil];
    // 中身は下から順にせり上がる
    [_table layoutIfNeeded];
    NSArray<UIView *> *cells = _table.visibleCells;
    for (NSUInteger i = 0; i < cells.count; i++) {
        cells[i].transform = CGAffineTransformMakeTranslation(0, 40);
        cells[i].alpha = 0;
        [UIView animateWithDuration:0.4 delay:0.08 + i * 0.025 usingSpringWithDamping:0.85 initialSpringVelocity:0 options:UIViewAnimationOptionAllowUserInteraction animations:^{
            cells[i].transform = CGAffineTransformIdentity;
            cells[i].alpha = 1;
        } completion:nil];
    }
}
- (void)close {
    [UIView animateWithDuration:0.25 delay:0 options:UIViewAnimationOptionCurveEaseIn animations:^{
        self.transform = CGAffineTransformMakeScale(0.3, 0.3);
        self.layer.cornerRadius = 60;
        self.alpha = 0;
    } completion:^(BOOL f) { [self removeFromSuperview]; }];
}
- (void)reload { [_table reloadData]; }
- (void)scrollViewDidScroll:(UIScrollView *)s {
    _navTitle.alpha = MAX(0, MIN(1, (s.contentOffset.y - 90) / 30));
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)t { return self.sections.count; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return [self.sections[s][@"rows"] count]; }
- (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)s { return self.sections[s][@"header"]; }
- (NSString *)tableView:(UITableView *)t titleForFooterInSection:(NSInteger)s { return self.sections[s][@"footer"]; }
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip {
    UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:nil];
    NSArray *r = self.sections[ip.section][@"rows"][ip.row];
    c.textLabel.text = r[0];
    c.textLabel.adjustsFontSizeToFitWidth = YES;
    c.textLabel.minimumScaleFactor = 0.7;
    c.imageView.image = LCHSBadge(r[1], r[2]);
    if (r.count > 4) c.detailTextLabel.text = ((NSString *(^)(void))r[4])();
    if ([r[3] isEqual:@"@barOffset"]) {
        // − 値 + のステッパー(1pt刻み)。変えたら即バーへ反映する
        UIView *box = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 168, 32)];
        UILabel *value = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, 58, 32)];
        value.textAlignment = NSTextAlignmentRight;
        value.font = [UIFont monospacedDigitSystemFontOfSize:15 weight:UIFontWeightMedium];
        value.textColor = UIColor.secondaryLabelColor;
        value.text = [NSString stringWithFormat:@"%+ldpt", (long)LCHSBarOffsetValue()];
        UIStepper *stepper = [[UIStepper alloc] initWithFrame:CGRectMake(66, 0, 94, 32)];
        stepper.minimumValue = -20;
        stepper.maximumValue = 40;
        stepper.stepValue = 1;
        stepper.value = LCHSBarOffsetValue();
        stepper.accessibilityLabel = L(@"下部バーのオフセット");
        __weak UILabel *wv = value;
        [stepper addAction:[UIAction actionWithHandler:^(UIAction *a) {
            NSInteger v = (NSInteger)((UIStepper *)a.sender).value;
            [UD setInteger:v forKey:kBarOffset];
            wv.text = [NSString stringWithFormat:@"%+ldpt", (long)v];
            [NSNotificationCenter.defaultCenter postNotificationName:kBarChanged object:nil];
        }] forControlEvents:UIControlEventValueChanged];
        [box addSubview:value];
        [box addSubview:stepper];
        c.accessoryView = box;
        c.selectionStyle = UITableViewCellSelectionStyleNone;
    } else if ([r[3] isKindOfClass:NSString.class]) {
        UISwitch *sw = [UISwitch new];
        NSString *key = r[3];
        sw.on = [UD boolForKey:key];
        [sw addAction:[UIAction actionWithHandler:^(UIAction *a) { [UD setBool:((UISwitch *)a.sender).on forKey:key]; }] forControlEvents:UIControlEventValueChanged];
        c.accessoryView = sw;
        c.selectionStyle = UITableViewCellSelectionStyleNone;
    } else c.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    return c;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [t deselectRowAtIndexPath:ip animated:YES];
    id v = self.sections[ip.section][@"rows"][ip.row][3];
    if (![v isKindOfClass:NSString.class]) ((void (^)(void))v)();
}
@end

#pragma mark - Home view

@interface LCHSHomeView : UIView <UIScrollViewDelegate, UIContextMenuInteractionDelegate, PHPickerViewControllerDelegate, UIDocumentPickerDelegate, UITextFieldDelegate, UIGestureRecognizerDelegate>
@property (copy) void (^onClose)(void);
@property (copy) void (^onLaunch)(void);
@property (copy) BOOL (^focusRunning)(NSString *folder);
- (void)reload;
- (void)openSettingsFrom:(UIView *)icon;
- (BOOL)goBack;
- (void)goFirstPage;
- (void)setVideoActive:(BOOL)on;
- (void)animateInFromFirstPage:(BOOL)first;
@end

@implementation LCHSHomeView {
    UIImageView *_wall;
    CAGradientLayer *_gradient;
    UIScrollView *_pages, *_libScroll;
    UIView *_library, *_folder;
    UITextField *_search;
    UIPageControl *_dots;
    CGPoint _origin;
    UIView *_panel;
    UIVisualEffectView *_dock;
    UIButton *_add, *_done;
    NSMutableDictionary<NSString *, NSValue *> *_frames;
    UIView *_videoView, *_marker;
    AVPlayer *_player;
    id _timeObserver;
    BOOL _videoActive, _dropValid;
    NSInteger _dropP, _dropR, _dropC;
    NSMutableDictionary<NSString *, NSString *> *_cells;
    NSTimer *_timer;
    CGPoint _pressPoint;
    LCHSItem *_pressed;
    LCHSMenu *_popup;
    NSTimeInterval _lastMove, _hoverSince;
    NSMutableDictionary<NSString *, NSMutableDictionary *> *_groups;
    NSString *_mergeID, *_hoverKey;
    NSTimer *_dragTimer;
    CGPoint _dragPoint;
    NSArray<LCHSApp *> *_apps;
    LCHSApp *_settings;
    BOOL _pickingWidget;
    NSMutableArray<NSString *> *_order, *_dockIDs; // _order はホームのグリッド順
    NSMutableDictionary<NSString *, LCHSItem *> *_views;
    BOOL _editing;
    NSString *_dragID;
    UIView *_proxy;
    CGPoint _grab;
    NSTimeInterval _lastFlip;
    CGSize _laidOut;
    UIEdgeInsets _laidInsets;
    NSInteger _homePages, _cols, _rows;
    CGFloat _cellW, _rowH;
}

// 下はバーの上で切れているので 0 固定。自分の safe area は本体の画面変化で揺れるので使わない
- (UIEdgeInsets)insets {
    UIEdgeInsets i = self.window.safeAreaInsets;
    i.bottom = 0;
    return i;
}

- (NSString *)wallpaperPath { return [LCHSDocs() stringByAppendingPathComponent:@"LCHomeScreen-wallpaper.jpg"]; }

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    _frames = [NSMutableDictionary dictionary];
    _cells = [NSMutableDictionary dictionary];
    self.backgroundColor = UIColor.blackColor;
    self.clipsToBounds = YES;
    _views = [NSMutableDictionary dictionary];
    _gradient = [CAGradientLayer layer];
    _gradient.colors = @[(id)[UIColor colorWithRed:.16 green:.20 blue:.46 alpha:1].CGColor,
                         (id)[UIColor colorWithRed:.45 green:.25 blue:.55 alpha:1].CGColor,
                         (id)[UIColor colorWithRed:.80 green:.45 blue:.48 alpha:1].CGColor];
    [self.layer addSublayer:_gradient];
    _wall = [UIImageView new];
    _wall.contentMode = UIViewContentModeScaleAspectFill;
    _wall.clipsToBounds = YES;
    _wall.image = [UIImage imageWithContentsOfFile:self.wallpaperPath];
    [self addSubview:_wall];
    _videoView = [UIView new];
    _videoView.backgroundColor = UIColor.blackColor; // フェードの間はここが見える
    _videoView.userInteractionEnabled = NO;
    _videoView.hidden = YES;
    [self addSubview:_videoView];
    [self loadVideo];

    _pages = [UIScrollView new];
    _pages.pagingEnabled = YES;
    _pages.showsHorizontalScrollIndicator = NO;
    _pages.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    _pages.delegate = self;
    [self addSubview:_pages];
    _dots = [UIPageControl new];
    _dots.userInteractionEnabled = NO;
    [self addSubview:_dots];
    _dock = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterial]];
    _dock.layer.cornerRadius = 30;
    _dock.layer.cornerCurve = kCACornerCurveContinuous;
    _dock.clipsToBounds = YES;
    [self addSubview:_dock];

    _library = [UIView new];
    _search = [UITextField new];
    _search.attributedPlaceholder = [[NSAttributedString alloc] initWithString:L(@"🔍 アプリライブラリ")
        attributes:@{NSForegroundColorAttributeName: [UIColor colorWithWhite:1 alpha:0.85]}];
    _search.textColor = UIColor.whiteColor;
    _search.textAlignment = NSTextAlignmentCenter;
    _search.backgroundColor = [UIColor colorWithWhite:0 alpha:0.55];
    _search.layer.cornerRadius = 24;
    _search.clearButtonMode = UITextFieldViewModeAlways;
    _search.returnKeyType = UIReturnKeyDone;
    _search.autocorrectionType = UITextAutocorrectionTypeNo;
    _search.delegate = self;
    [_search addTarget:self action:@selector(buildLibrary) forControlEvents:UIControlEventEditingChanged];
    [_library addSubview:_search];
    _libScroll = [UIScrollView new];
    _libScroll.alwaysBounceVertical = YES;
    _libScroll.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    _pages.scrollsToTop = NO;
    _libScroll.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    [_library addSubview:_libScroll];
    [_pages addSubview:_library];

    _done = [UIButton buttonWithType:UIButtonTypeSystem];
    [_done setTitle:L(@"完了") forState:UIControlStateNormal];
    _done.titleLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
    _done.tintColor = UIColor.whiteColor;
    _done.backgroundColor = [UIColor colorWithWhite:0 alpha:0.45];
    _done.layer.cornerRadius = 16;
    _done.hidden = YES;
    [_done addTarget:self action:@selector(endEditingHome) forControlEvents:UIControlEventTouchUpInside];
    [self addSubview:_done];

    _add = [UIButton buttonWithType:UIButtonTypeSystem];
    [_add setImage:[UIImage systemImageNamed:@"plus"] forState:UIControlStateNormal];
    _add.tintColor = UIColor.whiteColor;
    _add.backgroundColor = [UIColor colorWithWhite:0 alpha:0.45];
    _add.layer.cornerRadius = 16;
    _add.accessibilityLabel = L(@"ウィジェットや IPA を追加");
    _add.hidden = YES;
    [_add addTarget:self action:@selector(addWidget) forControlEvents:UIControlEventTouchUpInside];
    [self addSubview:_add];
    __weak typeof(self) me = self;
    _timer = [NSTimer scheduledTimerWithTimeInterval:1 repeats:YES block:^(NSTimer *t) { [me refreshWidgets]; }];
    UILongPressGestureRecognizer *lp = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(longPress:)];
    lp.minimumPressDuration = 0.4;
    lp.delegate = self;
    [self addGestureRecognizer:lp];
    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(emptyTap:)];
    tap.cancelsTouchesInView = NO;
    tap.delegate = self;
    [self addGestureRecognizer:tap];
    UITapGestureRecognizer *twice = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(doubleTap:)];
    twice.numberOfTapsRequired = 2;
    twice.cancelsTouchesInView = NO;
    twice.delaysTouchesEnded = NO;
    twice.delegate = self;
    [self addGestureRecognizer:twice];
    [self reload];
    return self;
}

// 開いている物を一段閉じる。閉じる物があれば YES
- (BOOL)goBack {
    if (_popup.superview) { [_popup removeFromSuperview]; return YES; }
    if (_folder) { [self closeFolder]; return YES; }
    if (_editing) { [self endEditingHome]; return YES; }
    if (_search.isFirstResponder || _search.text.length) {
        _search.text = @"";
        [_search resignFirstResponder];
        [self buildLibrary];
        return YES;
    }
    return NO;
}
- (void)goFirstPage {
    while ([self goBack]) {}
    [_pages setContentOffset:CGPointZero animated:YES];
}

- (void)refreshWidgets {
    if (self.hidden) return;
    for (LCHSItem *v in _views.allValues)
        if ([v isKindOfClass:LCHSWidget.class]) [(LCHSWidget *)v refresh];
}

- (NSArray<NSDictionary *> *)settingsSectionsFor:(LCHSSettings *)st {
    __weak typeof(self) me = self;
    __weak LCHSSettings *ws = st;
    NSString *(^pad)(void) = ^NSString *{
        NSInteger p = [UD integerForKey:kPad];
        return p < 0 ? L(@"詰める") : p > 0 ? L(@"広め") : L(@"標準");
    };
    return @[
        @{@"header": L(@"アプリの起動と表示"), @"rows": @[
            @[L(@"すべてマルチタスクで開く"), @"square.stack.fill", UIColor.systemBlueColor, kForce],
            @[L(@"最大化して開く"), @"arrow.up.left.and.arrow.down.right", UIColor.systemGreenColor, kMaxKey],
            @[L(@"Dock と上部バーを隠す"), @"dock.rectangle", UIColor.systemIndigoColor, kHideDock],
            @[L(@"アプリ下の余白"), @"arrow.up.and.down", UIColor.systemGrayColor, ^{ [me pickBottomPad:^{ [ws reload]; }]; }, pad]]},
        @{@"header": L(@"下部バーと言語"), @"rows": @[
            @[L(@"下部バーのオフセット"), @"slider.horizontal.3", UIColor.systemTealColor, @"@barOffset"],
            @[L(@"言語"), @"globe", UIColor.systemBlueColor, ^{ [me pickLanguage:ws]; }, ^{ return LCHSLanguageName(); }]]},
        @{@"header": L(@"ホーム画面"), @"footer": L(@"次回 LiveContainer を起動した時に、このホーム画面から始まります。"), @"rows": @[
            @[L(@"起動時にこの画面を開く"), @"house.fill", UIColor.systemBlueColor, kLaunchHome],
            @[L(@"ホーム画面を編集"), @"apps.iphone", UIColor.systemPurpleColor, ^{ [ws close]; [me beginEditingHome]; }],
            @[L(@"ウィジェットを追加"), @"square.grid.2x2.fill", UIColor.systemTealColor, ^{ [ws close]; [me beginEditingHome]; [me addWidget]; }],
            @[L(@"削除したアプリを戻す"), @"arrow.uturn.backward", UIColor.systemOrangeColor, ^{ [UD removeObjectForKey:kRemoved]; [me reload]; [ws close]; }]]},
        @{@"header": L(@"壁紙"), @"footer": L(@"動画は音なしでループし、つなぎ目は1秒ずつフェードします。"), @"rows": @[
            @[L(@"写真を選ぶ"), @"photo.fill", UIColor.systemCyanColor, ^{ [me pickWallpaper]; }],
            @[L(@"動画を選ぶ"), @"film.fill", UIColor.systemPinkColor, ^{ [me pickVideo]; }],
            @[L(@"標準の壁紙に戻す"), @"trash.fill", UIColor.systemRedColor, ^{ [me resetWallpaper]; }]]},
        @{@"header": @"LiveContainer", @"rows": @[
            @[L(@"IPA をインポート"), @"square.and.arrow.down.fill", UIColor.systemBlueColor, ^{ [ws close]; [me importIPA]; }],
            @[L(@"LiveContainer の画面を開く"), @"shippingbox.fill", UIColor.systemBrownColor, ^{ [ws removeFromSuperview]; if (me.onClose) me.onClose(); }]]},
    ];
}

- (void)openSettingsFrom:(UIView *)icon {
    for (UIView *v in self.window.subviews)
        if ([v isKindOfClass:LCHSSettings.class]) {
            LCHSSettings *st = (LCHSSettings *)v;
            st.sections = [self settingsSectionsFor:st]; // 言語などが古いままにならないように作り直す
            [st refreshLanguage];
            v.hidden = NO;
            [self.window bringSubviewToFront:v];
            return;
        }
    LCHSSettings *st = [LCHSSettings new];
    st.sections = [self settingsSectionsFor:st];
    [st openFrom:[icon convertRect:icon.bounds toView:self.window] in:self.window];
}

- (void)pickLanguage:(LCHSSettings *)st {
    UIAlertController *al = [UIAlertController alertControllerWithTitle:L(@"言語") message:nil preferredStyle:UIAlertControllerStyleAlert];
    __weak typeof(self) me = self;
    __weak LCHSSettings *ws = st;
    NSArray *codes = @[@"ja", @"en", @"zh-Hans"];
    NSArray *names = @[@"日本語", @"English", @"简体中文"];
    for (NSInteger i = 0; i < 3; i++) {
        NSString *code = codes[i];
        NSString *title = [LCHSLanguage() isEqualToString:code] ? [names[i] stringByAppendingString:@" ✓"] : names[i];
        [al addAction:[UIAlertAction actionWithTitle:title style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
            [UD setObject:code forKey:kLang];
            [NSNotificationCenter.defaultCenter postNotificationName:kLangChanged object:nil];
            [me refreshLanguage];
            ws.sections = [me settingsSectionsFor:ws];
            [ws refreshLanguage];
        }]];
    }
    [al addAction:[UIAlertAction actionWithTitle:L(@"キャンセル") style:UIAlertActionStyleCancel handler:nil]];
    [LCHSTopVC(self) presentViewController:al animated:YES completion:nil];
}

// 言語切替をホーム全体へ即反映する(設定画面とバーは呼び出し側/通知で更新)
- (void)refreshLanguage {
    _search.attributedPlaceholder = [[NSAttributedString alloc] initWithString:L(@"🔍 アプリライブラリ")
        attributes:@{NSForegroundColorAttributeName: [UIColor colorWithWhite:1 alpha:0.85]}];
    [_done setTitle:L(@"完了") forState:UIControlStateNormal];
    _add.accessibilityLabel = L(@"ウィジェットや IPA を追加");
    [self reload];
    [self buildLibrary];
    [self refreshWidgets];
}

- (void)pickBottomPad:(void (^)(void))done {
    UIAlertController *al = [UIAlertController alertControllerWithTitle:L(@"アプリ下の余白") message:L(@"アプリの下のメニューの位置を調整します。") preferredStyle:UIAlertControllerStyleAlert];
    NSArray *titles = @[L(@"詰める"), L(@"標準"), L(@"広め")];
    for (NSInteger i = 0; i < 3; i++) {
        NSInteger pad = [@[@-14, @0, @10][i] integerValue];
        NSString *title = [UD integerForKey:kPad] == pad ? [titles[i] stringByAppendingString:@" ✓"] : titles[i];
        [al addAction:[UIAlertAction actionWithTitle:title style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) { [UD setInteger:pad forKey:kPad]; done(); }]];
    }
    [al addAction:[UIAlertAction actionWithTitle:L(@"キャンセル") style:UIAlertActionStyleCancel handler:nil]];
    [LCHSTopVC(self) presentViewController:al animated:YES completion:nil];
}

- (void)addWidget {
    UIAlertController *al = [UIAlertController alertControllerWithTitle:L(@"追加") message:nil preferredStyle:UIAlertControllerStyleAlert];
    __weak typeof(self) me = self;
    for (NSString *type in @[@"clock", @"date", @"battery", @"storage", @"photo"])
        [al addAction:[UIAlertAction actionWithTitle:LCHSWidgetName(type) style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) { [me insertWidget:type]; }]];
    [al addAction:[UIAlertAction actionWithTitle:L(@"IPA をインポート") style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) { [me importIPA]; }]];
    [al addAction:[UIAlertAction actionWithTitle:L(@"キャンセル") style:UIAlertActionStyleCancel handler:nil]];
    [LCHSTopVC(self) presentViewController:al animated:YES completion:nil];
}
- (void)importIPA {
    NSMutableArray<UTType *> *types = [NSMutableArray array];
    for (NSString *ext in @[@"ipa", @"tipa"]) {
        UTType *t = [UTType typeWithFilenameExtension:ext];
        if (t) [types addObject:t];
    }
    UIDocumentPickerViewController *p = [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:types asCopy:YES];
    p.delegate = self;
    [LCHSTopVC(self) presentViewController:p animated:YES completion:nil];
}
// インストール本体は LiveContainer の install URL に任せ、進捗が見える本体の画面へ移る
- (void)documentPicker:(UIDocumentPickerViewController *)picker didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    NSURL *src = urls.firstObject;
    if (!src) return;
    if (![@[@"ipa", @"tipa"] containsObject:src.pathExtension.lowercaseString]) {
        NSString *name = [self storeVideo:src];
        if (name) [self useVideo:name];
        else [self showError:L(@"動画を読み込めませんでした")];
        return;
    }
    NSFileManager *fm = NSFileManager.defaultManager;
    NSString *dir = [NSTemporaryDirectory() stringByAppendingPathComponent:@"LCHomeScreenImport"];
    [fm removeItemAtPath:dir error:nil];
    [fm createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
    NSURL *dst = [NSURL fileURLWithPath:[dir stringByAppendingPathComponent:src.lastPathComponent]];
    NSError *err = nil;
    if (![fm moveItemAtURL:src toURL:dst error:&err]) { [self showError:err.localizedDescription]; return; }
    NSURLComponents *c = [NSURLComponents componentsWithURL:[self launchURL:@""] resolvingAgainstBaseURL:NO];
    c.host = @"install";
    c.queryItems = @[[NSURLQueryItem queryItemWithName:@"url" value:dst.absoluteString]];
    if (self.onClose) self.onClose();
    [UIApplication.sharedApplication openURL:c.URL options:@{} completionHandler:nil];
}
- (void)insertWidget:(NSString *)type {
    [_order insertObject:[NSString stringWithFormat:@"@w:%@:S:%u", type, arc4random()] atIndex:0];
    [self save];
    [self arrange:YES];
    NSString *wid = _order.firstObject;
    CGFloat W = MAX(1, self.bounds.size.width);
    [_pages setContentOffset:CGPointMake(floor(CGRectGetMidX(_frames[wid].CGRectValue) / W) * W, 0) animated:YES];
}
- (void)resizeWidget:(NSString *)wid {
    NSUInteger i = [_order indexOfObject:wid];
    NSMutableArray *p = [[wid componentsSeparatedByString:@":"] mutableCopy];
    if (i == NSNotFound || p.count < 4) return;
    p[2] = [p[2] isEqualToString:@"S"] ? @"M" : @"S";
    _order[i] = [p componentsJoinedByString:@":"];
    [self movePositionFrom:wid to:_order[i]];
    [self save];
    [self arrange:YES];
}

#pragma mark Model

- (void)reload {
    if (_dragID) return;
    _apps = LCHSScanApps();
    LCHSApp *settings = [LCHSApp new];
    settings.folder = kSettingsID;
    settings.name = L(@"ホーム設定");
    NSMutableArray *ids = [[_apps valueForKey:@"folder"] mutableCopy];
    [ids addObject:kSettingsID];
    _settings = settings;
    NSArray *removed = [UD stringArrayForKey:kRemoved] ?: @[];
    _groups = [NSMutableDictionary dictionary];
    NSMutableArray *grouped = [NSMutableArray array];
    NSMutableDictionary<NSString *, NSString *> *solo = [NSMutableDictionary dictionary]; // 1個だけ残ったフォルダはアプリに戻す
    [[UD dictionaryForKey:kGroups] enumerateKeysAndObjectsUsingBlock:^(NSString *fid, NSDictionary *g, BOOL *stop) {
        NSMutableArray *list = [NSMutableArray array];
        for (NSString *f in g[@"apps"])
            if ([ids containsObject:f] && ![removed containsObject:f]) [list addObject:f];
        if (list.count >= 2) {
            self->_groups[fid] = [@{@"name": g[@"name"] ?: L(@"フォルダ"), @"apps": list} mutableCopy];
            [grouped addObjectsFromArray:list];
        } else if (list.count == 1) solo[fid] = list[0];
    }];
    [ids addObjectsFromArray:_groups.allKeys];
    NSArray *(^fix)(NSArray *) = ^NSArray *(NSArray *src) {
        NSMutableArray *out = [NSMutableArray array];
        for (NSString *f in src ?: @[]) [out addObject:solo[f] ?: f];
        return out;
    };
    _dockIDs = [NSMutableArray array];
    for (NSString *f in fix([UD stringArrayForKey:kDock]))
        if ([ids containsObject:f] && _dockIDs.count < 4) [_dockIDs addObject:f];
    _order = [NSMutableArray array];
    for (NSString *f in fix([UD stringArrayForKey:kOrder]))
        if (([ids containsObject:f] || [f hasPrefix:@"@w:"]) && ![_order containsObject:f]) [_order addObject:f];
    for (NSString *f in ids) if (![_order containsObject:f]) [_order addObject:f]; // 新規は末尾
    [_order removeObjectsInArray:_dockIDs];
    [_order removeObjectsInArray:removed];
    [_order removeObjectsInArray:grouped];
    [_dockIDs removeObjectsInArray:grouped];
    [_popup removeFromSuperview];
    [_views.allValues makeObjectsPerformSelector:@selector(removeFromSuperview)];
    [_views removeAllObjects];
    _laidOut = CGSizeZero;
    [self setNeedsLayout];
}

- (void)save {
    [UD setObject:_order forKey:kOrder];
    [UD setObject:_dockIDs forKey:kDock];
    [UD setObject:_groups forKey:kGroups];
}

- (LCHSApp *)appFor:(NSString *)folder {
    if ([folder isEqualToString:kSettingsID]) return _settings;
    for (LCHSApp *a in _apps) if ([a.folder isEqualToString:folder]) return a;
    return nil;
}

- (LCHSItem *)itemView:(NSString *)iid {
    LCHSItem *v = _views[iid];
    if (v) return v;
    if ([iid hasPrefix:@"@w:"]) {
        v = [[LCHSWidget alloc] initWithID:iid];
        [v addTarget:self action:@selector(widgetTapped:) forControlEvents:UIControlEventTouchUpInside];
    } else {
        v = [[LCHSIcon alloc] initWithApp:[iid hasPrefix:@"@f:"] ? [self groupApp:iid] : [self appFor:iid]];
        [v addTarget:self action:@selector(launch:) forControlEvents:UIControlEventTouchUpInside];
    }
    [v addMinusTarget:self action:@selector(removeTapped:)];
    _views[iid] = v;
    return v;
}

#pragma mark Groups

- (LCHSApp *)groupApp:(NSString *)fid {
    LCHSApp *a = [LCHSApp new];
    a.folder = fid;
    a.name = _groups[fid][@"name"] ?: L(@"フォルダ");
    NSArray *list = _groups[fid][@"apps"];
    a.custom = [[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(120, 120)] imageWithActions:^(UIGraphicsImageRendererContext *c) {
        [[UIColor colorWithWhite:0.85 alpha:0.45] setFill];
        [c fillRect:CGRectMake(0, 0, 120, 120)];
        for (NSInteger i = 0; i < MIN(9, (NSInteger)list.count); i++) {
            CGRect r = CGRectMake(11 + (i % 3) * 35, 11 + (i / 3) * 35, 28, 28);
            CGContextSaveGState(c.CGContext);
            [[UIBezierPath bezierPathWithRoundedRect:r cornerRadius:7] addClip];
            [[self appFor:list[i]].icon drawInRect:r];
            CGContextRestoreGState(c.CGContext);
        }
    }];
    return a;
}

- (void)dropView:(NSString *)iid {
    [_views[iid] removeFromSuperview];
    [_views removeObjectForKey:iid];
}

// app を target(アプリ or フォルダ)に重ねる。アプリ同士なら新しいフォルダ
- (void)merge:(NSString *)app into:(NSString *)target {
    if ([app isEqualToString:target]) return;
    NSMutableArray *list = [target hasPrefix:@"@f:"] ? _order : ([_order containsObject:target] ? _order : _dockIDs);
    NSString *fid = target;
    if ([target hasPrefix:@"@f:"]) {
        if (!_groups[fid]) return;
        NSMutableArray *apps = [_groups[fid][@"apps"] mutableCopy];
        if (![apps containsObject:app]) [apps addObject:app];
        _groups[fid][@"apps"] = apps;
        [_order removeObject:app];
        [_dockIDs removeObject:app];
    } else {
        fid = [@"@f:" stringByAppendingString:NSUUID.UUID.UUIDString];
        _groups[fid] = [@{@"name": [self appFor:target].category ?: L(@"フォルダ"), @"apps": @[target, app]} mutableCopy];
        [_order removeObject:app];
        [_dockIDs removeObject:app];
        NSUInteger i = [list indexOfObject:target];
        if (i == NSNotFound) { [_order addObject:fid]; } else list[i] = fid;
        [self movePositionFrom:target to:fid];
    }
    [self dropView:fid];
    [self save];
    [self arrange:YES];
}

// フォルダが1個以下になったら解除する
- (void)tidyGroup:(NSString *)fid {
    NSArray *apps = _groups[fid][@"apps"];
    [self dropView:fid];
    if (apps.count >= 2) return;
    NSMutableArray *list = [_dockIDs containsObject:fid] ? _dockIDs : _order;
    NSUInteger i = [list indexOfObject:fid];
    if (i != NSNotFound) {
        if (apps.count) { list[i] = apps[0]; [self movePositionFrom:fid to:apps[0]]; }
        else [list removeObjectAtIndex:i];
    }
    [_groups removeObjectForKey:fid];
}

- (void)takeOut:(NSString *)app from:(NSString *)fid {
    NSMutableArray *apps = [_groups[fid][@"apps"] mutableCopy];
    [apps removeObject:app];
    _groups[fid][@"apps"] = apps;
    [_order addObject:app];
    [self tidyGroup:fid];
    [self save];
    [self arrange:YES];
    [self closeFolder];
    if (_groups[fid]) [self openGroup:fid];
}

- (void)dissolveGroup:(NSString *)fid {
    NSMutableArray *list = [_dockIDs containsObject:fid] ? _dockIDs : _order;
    NSUInteger i = [list indexOfObject:fid];
    NSArray *apps = _groups[fid][@"apps"];
    [self dropView:fid];
    [_groups removeObjectForKey:fid];
    if (i != NSNotFound) [list removeObjectAtIndex:i];
    if (apps.count) [self movePositionFrom:fid to:apps[0]];
    NSUInteger at = (i != NSNotFound && list == _order) ? i : _order.count;
    [_order insertObjects:apps ?: @[] atIndexes:[NSIndexSet indexSetWithIndexesInRange:NSMakeRange(at, apps.count)]];
    [self save];
    [self arrange:YES];
}

- (void)setOrigin:(id)view {
    if ([view isKindOfClass:UIView.class])
        _origin = [self convertPoint:CGPointMake(CGRectGetMidX(((UIView *)view).bounds), CGRectGetMidY(((UIView *)view).bounds)) fromView:view];
}

- (void)openGroup:(NSString *)fid {
    NSMutableArray *apps = [NSMutableArray array];
    for (NSString *f in _groups[fid][@"apps"])
        if ([self appFor:f]) [apps addObject:[self appFor:f]];
    [self openFolder:_groups[fid][@"name"] apps:apps group:fid];
}

- (void)renameGroup:(NSString *)fid {
    UIAlertController *al = [UIAlertController alertControllerWithTitle:L(@"フォルダ名") message:nil preferredStyle:UIAlertControllerStyleAlert];
    [al addTextFieldWithConfigurationHandler:^(UITextField *t) { t.text = self->_groups[fid][@"name"]; }];
    __weak UIAlertController *wa = al;
    [al addAction:[UIAlertAction actionWithTitle:L(@"保存") style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        NSString *name = wa.textFields.firstObject.text;
        if (!name.length || !self->_groups[fid]) return;
        BOOL open = self->_folder != nil;
        self->_groups[fid][@"name"] = name;
        [self dropView:fid];
        [self save];
        [self arrange:NO];
        if (open) [self openGroup:fid];
    }]];
    [al addAction:[UIAlertAction actionWithTitle:L(@"キャンセル") style:UIAlertActionStyleCancel handler:nil]];
    [LCHSTopVC(self) presentViewController:al animated:YES completion:nil];
}

// 長押しメニューからフォルダに入れる(ドラッグしなくてもよいように)
- (void)chooseGroupFor:(NSString *)app {
    UIAlertController *al = [UIAlertController alertControllerWithTitle:L(@"フォルダに入れる") message:nil preferredStyle:UIAlertControllerStyleAlert];
    for (NSString *fid in _groups)
        [al addAction:[UIAlertAction actionWithTitle:_groups[fid][@"name"] style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) { [self merge:app into:fid]; }]];
    [al addAction:[UIAlertAction actionWithTitle:L(@"新規フォルダ") style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        NSString *fid = [@"@f:" stringByAppendingString:NSUUID.UUID.UUIDString];
        self->_groups[fid] = [@{@"name": L(@"フォルダ"), @"apps": @[app]} mutableCopy];
        NSMutableArray *list = [self->_dockIDs containsObject:app] ? self->_dockIDs : self->_order;
        NSUInteger i = [list indexOfObject:app];
        if (i == NSNotFound) return;
        list[i] = fid;
        [self movePositionFrom:app to:fid];
        [self arrange:YES];
        [self pickSecondApp:fid];
    }]];
    [al addAction:[UIAlertAction actionWithTitle:L(@"キャンセル") style:UIAlertActionStyleCancel handler:nil]];
    [LCHSTopVC(self) presentViewController:al animated:YES completion:nil];
}
- (void)pickSecondApp:(NSString *)fid {
    UIAlertController *al = [UIAlertController alertControllerWithTitle:L(@"一緒に入れるアプリ") message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    for (NSString *f in [_order arrayByAddingObjectsFromArray:_dockIDs]) {
        if ([f hasPrefix:@"@"]) continue;
        [al addAction:[UIAlertAction actionWithTitle:[self appFor:f].name style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
            [self merge:f into:fid];
            [self renameGroup:fid];
        }]];
    }
    [al addAction:[UIAlertAction actionWithTitle:L(@"キャンセル") style:UIAlertActionStyleCancel handler:^(UIAlertAction *a) {
        [self tidyGroup:fid];
        [self save];
        [self arrange:YES];
    }]];
    al.popoverPresentationController.sourceView = self;
    al.popoverPresentationController.sourceRect = CGRectMake(self.bounds.size.width / 2, self.bounds.size.height / 2, 1, 1);
    [LCHSTopVC(self) presentViewController:al animated:YES completion:nil];
}

- (void)widgetTapped:(LCHSWidget *)w {
    if (_editing || ![w.type isEqualToString:@"photo"]) return;
    _pickingWidget = YES;
    [self presentPicker];
}

#pragma mark Layout

- (void)didMoveToWindow {
    [super didMoveToWindow];
    [self setNeedsLayout];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGRect b = self.bounds;
    if (!self.window || b.size.width < 1) return;
    if (CGSizeEqualToSize(b.size, _laidOut) && UIEdgeInsetsEqualToEdgeInsets(self.insets, _laidInsets)) return;
    _laidOut = b.size;
    _laidInsets = self.insets;
    NSInteger page = _dots.currentPage; // 再配置してもページを保つ
    UIEdgeInsets in = self.insets;
    CGFloat W = b.size.width, H = b.size.height;
    _gradient.frame = b;
    _wall.frame = b;
    _videoView.frame = b;
    for (CALayer *l in _videoView.layer.sublayers) l.frame = _videoView.bounds;
    _add.frame = CGRectMake(in.left + 12, in.top + 2, 48, 32);
    _done.frame = CGRectMake(W - in.right - 76, in.top + 2, 64, 32);
    CGFloat dockW = MIN(W - in.left - in.right - 24, 420), dockH = 88;
    _dock.frame = CGRectMake((W - dockW) / 2, H - MAX(in.bottom, 10) - dockH, dockW, dockH);
    _pages.frame = CGRectMake(0, in.top + 40, W, H - in.top - 40);
    _dots.frame = CGRectMake(0, _dock.frame.origin.y - 30, W, 26);
    CGFloat gridW = W - in.left - in.right - 16;
    CGFloat gridH = _dots.frame.origin.y - _pages.frame.origin.y;
    _cols = MAX(4, (NSInteger)(gridW / 130));
    _rows = MAX(1, (NSInteger)(gridH / 96));
    _cellW = gridW / _cols;
    _rowH = gridH / _rows;
    [self closeFolder];
    [self arrange:NO];
    [self buildLibrary];
    _pages.contentOffset = CGPointMake(MIN(page, _homePages) * W, 0);
    [self pageChanged];
}

- (CGRect)cellFrame:(NSInteger)i {
    NSInteger per = _cols * _rows, p = i / per, k = i % per;
    return CGRectMake(p * self.bounds.size.width + self.insets.left + 8 + (k % _cols) * _cellW,
                      (k / _cols) * _rowH + 10, _cellW, 84);
}

- (NSString *)gridKey { return [NSString stringWithFormat:@"%ldx%ld", (long)_cols, (long)_rows]; }
- (NSMutableDictionary *)positions {
    return [[UD dictionaryForKey:kPos][self.gridKey] mutableCopy] ?: [NSMutableDictionary dictionary];
}
- (void)setPositions:(NSDictionary *)pos {
    NSMutableDictionary *all = [[UD dictionaryForKey:kPos] mutableCopy] ?: [NSMutableDictionary dictionary];
    all[self.gridKey] = pos;
    [UD setObject:all forKey:kPos];
}
// フォルダ化やサイズ変更で ID が替わっても、同じ場所に置く
- (void)movePositionFrom:(NSString *)old to:(NSString *)new {
    NSMutableDictionary *all = [[UD dictionaryForKey:kPos] mutableCopy];
    for (NSString *grid in all.allKeys) {
        NSMutableDictionary *pos = [all[grid] mutableCopy];
        if (!pos[old]) continue;
        pos[new] = pos[old];
        [pos removeObjectForKey:old];
        all[grid] = pos;
    }
    if (all) [UD setObject:all forKey:kPos];
}

- (void)sizeOf:(NSString *)iid width:(NSInteger *)w height:(NSInteger *)h {
    *w = *h = 1;
    if ([iid hasPrefix:@"@w:"]) {
        *w = MIN(_cols, [iid containsString:@":M:"] ? 4 : 2);
        *h = MIN(_rows, 2);
    }
}
- (NSArray<NSString *> *)cellsAtPage:(NSInteger)p row:(NSInteger)r col:(NSInteger)c width:(NSInteger)w height:(NSInteger)h {
    NSMutableArray *keys = [NSMutableArray array];
    for (NSInteger dy = 0; dy < h; dy++)
        for (NSInteger dx = 0; dx < w; dx++)
            [keys addObject:[NSString stringWithFormat:@"%ld,%ld,%ld", (long)p, (long)(r + dy), (long)(c + dx)]];
    return keys;
}

// 保存した場所に置く。場所が無い物(新しいアプリなど)だけ最初の空きへ
- (void)pack {
    [_frames removeAllObjects];
    [_cells removeAllObjects];
    NSMutableDictionary *pos = self.positions, *place = [NSMutableDictionary dictionary];
    NSMutableArray *rest = [NSMutableArray array];
    BOOL (^take)(NSString *, NSInteger, NSInteger, NSInteger) = ^BOOL(NSString *iid, NSInteger p, NSInteger r, NSInteger c) {
        NSInteger w, h;
        [self sizeOf:iid width:&w height:&h];
        if (p < 0 || r < 0 || c < 0 || r + h > self->_rows || c + w > self->_cols) return NO;
        NSArray *keys = [self cellsAtPage:p row:r col:c width:w height:h];
        for (NSString *k in keys) if (self->_cells[k]) return NO;
        for (NSString *k in keys) self->_cells[k] = iid;
        place[iid] = @[@(p), @(r), @(c)];
        return YES;
    };
    for (NSString *iid in _order) {
        NSArray *a = [pos[iid] componentsSeparatedByString:@","];
        if (a.count != 3 || !take(iid, [a[0] integerValue], [a[1] integerValue], [a[2] integerValue])) [rest addObject:iid];
    }
    for (NSString *iid in rest) {
        BOOL placed = NO;
        for (NSInteger p = 0; !placed && p < 100; p++)
            for (NSInteger r = 0; r < _rows && !placed; r++)
                for (NSInteger c = 0; c < _cols && !placed; c++) placed = take(iid, p, r, c);
    }
    NSMutableIndexSet *used = [NSMutableIndexSet indexSet];
    for (NSArray *a in place.allValues) [used addIndex:[a[0] integerValue]];
    BOOL compact = !_editing && !_dragID; // 編集中以外は空のページを詰める
    NSInteger maxPage = 0;
    [_cells removeAllObjects];
    CGFloat W = self.bounds.size.width, left = self.insets.left + 8;
    for (NSString *iid in place) {
        NSInteger p = [place[iid][0] integerValue], r = [place[iid][1] integerValue], c = [place[iid][2] integerValue], w, h;
        if (compact) p = [used countOfIndexesInRange:NSMakeRange(0, p)];
        [self sizeOf:iid width:&w height:&h];
        for (NSString *k in [self cellsAtPage:p row:r col:c width:w height:h]) _cells[k] = iid;
        pos[iid] = [NSString stringWithFormat:@"%ld,%ld,%ld", (long)p, (long)r, (long)c];
        _frames[iid] = [NSValue valueWithCGRect:CGRectMake(p * W + left + c * _cellW, r * _rowH + 10,
                                                           w * _cellW, h == 1 ? 84 : MIN(h * _rowH - 10, _cellW * 2 - 20))];
        maxPage = MAX(maxPage, p);
    }
    self.positions = pos;
    _homePages = maxPage + 1 + (_editing ? 1 : 0); // 編集中は新しいページへ運べる
}

- (void)arrange:(BOOL)animated {
    CGFloat W = self.bounds.size.width;
    if (_cols < 1 || _rows < 1) return;
    for (NSString *f in _views.allKeys)
        if (![_order containsObject:f] && ![_dockIDs containsObject:f]) {
            [_views[f] removeFromSuperview];
            [_views removeObjectForKey:f];
        }
    [self pack];
    void (^work)(void) = ^{
        for (NSString *iid in self->_order) {
            LCHSItem *v = [self itemView:iid];
            if (v.superview != self->_pages) [self->_pages addSubview:v];
            CGRect f = self->_frames[iid].CGRectValue;
            v.bounds = CGRectMake(0, 0, f.size.width, f.size.height);
            v.center = CGPointMake(CGRectGetMidX(f), CGRectGetMidY(f));
            if ([v isKindOfClass:LCHSIcon.class]) ((LCHSIcon *)v).label.hidden = NO;
            v.alpha = [iid isEqualToString:self->_dragID] ? 0 : 1;
            [v setEditing:self->_editing removable:![iid isEqualToString:kSettingsID]];
        }
        CGFloat dw = self->_dock.bounds.size.width / 4, x0 = (self->_dock.bounds.size.width - dw * self->_dockIDs.count) / 2;
        for (NSInteger i = 0; i < (NSInteger)self->_dockIDs.count; i++) {
            LCHSIcon *v = (LCHSIcon *)[self itemView:self->_dockIDs[i]];
            if (v.superview != self->_dock.contentView) [self->_dock.contentView addSubview:v];
            v.label.hidden = YES;
            v.bounds = CGRectMake(0, 0, dw, 62);
            v.center = CGPointMake(x0 + dw * (i + 0.5), 44);
            v.alpha = [v.itemID isEqualToString:self->_dragID] ? 0 : 1;
            [v setEditing:self->_editing removable:NO];
        }
    };
    if (animated) [UIView animateWithDuration:0.3 delay:0 usingSpringWithDamping:0.85 initialSpringVelocity:0
                                      options:UIViewAnimationOptionAllowUserInteraction animations:work completion:nil];
    else [UIView performWithoutAnimation:work];
    _library.frame = CGRectMake(W * _homePages, 0, W, _pages.bounds.size.height);
    _pages.contentSize = CGSizeMake(W * (_homePages + 1), _pages.bounds.size.height);
    _dots.numberOfPages = _homePages + 1;
    [self pageChanged];
}

- (void)pageChanged {
    CGFloat W = _pages.bounds.size.width;
    if (W < 1) return;
    CGFloat pos = _pages.contentOffset.x / W;
    _dots.currentPage = lround(pos);
    // ライブラリへ近づくほど Dock とドットを下へ逃がす
    CGFloat t = MAX(0, MIN(1, pos - (_homePages - 1)));
    _dock.transform = CGAffineTransformMakeTranslation(0, t * 130);
    _dots.alpha = 1 - t;
    if (t < 0.5) [_search resignFirstResponder];
}
- (void)scrollViewDidScroll:(UIScrollView *)s { if (s == _pages) [self pageChanged]; }

#pragma mark Edit & drag

- (LCHSItem *)itemAt:(CGPoint)p {
    UIView *v = [self hitTest:p withEvent:nil];
    while (v && v != self) {
        if ([v isKindOfClass:LCHSItem.class])
            return (v.superview == _pages || v.superview == _dock.contentView) ? (LCHSItem *)v : nil;
        v = v.superview;
    }
    return nil;
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldReceiveTouch:(UITouch *)touch {
    if ([touch.view isKindOfClass:UIButton.class]) return NO;
    for (UIView *v = touch.view; v && v != self; v = v.superview)
        if (v == _library || v == _folder || v == _popup) return NO;
    return YES;
}

- (void)emptyTap:(UITapGestureRecognizer *)g {
    if (_editing && ![self itemAt:[g locationInView:self]]) [self endEditingHome];
}

// 何もない所のダブルタップで LiveContainer の画面へ
- (void)doubleTap:(UITapGestureRecognizer *)g {
    if (!_editing && ![self itemAt:[g locationInView:self]] && self.onClose) self.onClose();
}

- (void)beginEditingHome {
    _editing = YES;
    _done.hidden = NO;
    _add.hidden = NO;
    [self arrange:YES];
}
- (void)endEditingHome {
    _editing = NO;
    _done.hidden = YES;
    _add.hidden = YES;
    [self save];
    [self arrange:YES];
}

- (void)showMenuFor:(LCHSItem *)item {
    __weak typeof(self) me = self;
    NSString *iid = item.itemID;
    NSMutableArray *t = [NSMutableArray array], *a = [NSMutableArray array];
    if ([item isKindOfClass:LCHSWidget.class]) {
        [t addObject:L(@"サイズを変更")]; [a addObject:^{ [me resizeWidget:iid]; }];
        [t addObject:L(@"ウィジェットを削除")]; [a addObject:^{ [me removeID:iid]; }];
    } else if ([iid hasPrefix:@"@f:"]) {
        [t addObject:L(@"名前を変更")]; [a addObject:^{ [me renameGroup:iid]; }];
        [t addObject:L(@"フォルダを解除")]; [a addObject:^{ [me dissolveGroup:iid]; }];
    } else if (![iid isEqualToString:kSettingsID]) {
        LCHSApp *app = ((LCHSIcon *)item).app;
        [t addObject:L(@"アプリ情報 (Bundle ID)")]; [a addObject:^{ LCHSShowInfo(app, me); }];
        [t addObject:L(@"フォルダに入れる")]; [a addObject:^{ [me chooseGroupFor:iid]; }];
        [t addObject:L(@"ホーム画面から削除")]; [a addObject:^{ [me removeID:iid]; }];
    }
    [t addObject:L(@"ホーム画面を編集")]; [a addObject:^{ [me beginEditingHome]; }];
    _popup = [LCHSMenu new];
    [_popup showIn:self near:[item convertRect:item.bounds toView:self] titles:t actions:a];
}

- (void)startDrag:(LCHSItem *)item at:(CGPoint)p {
    _dragID = item.itemID;
    CGPoint c = [item.superview convertPoint:item.center toView:self];
    _grab = CGPointMake(c.x - _pressPoint.x, c.y - _pressPoint.y);
    UIView *shot;
    if ([item isKindOfClass:LCHSIcon.class]) {
        UIImageView *iv = [[UIImageView alloc] initWithImage:((LCHSIcon *)item).app.icon];
        iv.frame = CGRectMake(0, 0, 66, 66);
        iv.layer.cornerRadius = 15;
        iv.clipsToBounds = YES;
        shot = iv;
        _grab.y -= 11;
    } else {
        shot = [item snapshotViewAfterScreenUpdates:NO] ?: [UIView new];
        shot.frame = CGRectMake(0, 0, item.bounds.size.width, item.bounds.size.height);
    }
    _proxy = [[UIView alloc] initWithFrame:shot.bounds];
    [_proxy addSubview:shot];
    _proxy.center = CGPointMake(p.x + _grab.x, p.y + _grab.y);
    _proxy.layer.shadowOpacity = 0.45;
    _proxy.layer.shadowRadius = 12;
    _proxy.layer.shadowOffset = CGSizeMake(0, 8);
    [self addSubview:_proxy];
    [UIView animateWithDuration:0.18 animations:^{ self->_proxy.transform = CGAffineTransformMakeScale(1.15, 1.15); }];
    LCHSJiggle(shot, YES, 0.035);
    _pages.scrollEnabled = NO;
    _lastFlip = CACurrentMediaTime();
    item.alpha = 0;
    _hoverKey = nil;
    _dragPoint = p;
    __weak typeof(self) me = self;
    [_dragTimer invalidate]; // 指を止めていても判定できるように
    _dragTimer = [NSTimer scheduledTimerWithTimeInterval:0.1 repeats:YES block:^(NSTimer *t) { [me dragTick]; }];
}

// 長押し → メニュー。そのまま指を動かすと編集モードでドラッグ
- (void)longPress:(UILongPressGestureRecognizer *)g {
    CGPoint p = [g locationInView:self];
    if (g.state == UIGestureRecognizerStateBegan) {
        _pressPoint = p;
        _pressed = [self itemAt:p];
        [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium] impactOccurred];
        if (!_pressed) [self beginEditingHome];
        else if (_editing) [self startDrag:_pressed at:p];
        else [self showMenuFor:_pressed];
    } else if (g.state == UIGestureRecognizerStateChanged) {
        if (!_dragID && _pressed && hypot(p.x - _pressPoint.x, p.y - _pressPoint.y) > 12) {
            [_popup removeFromSuperview];
            [self startDrag:_pressed at:p];
            [self beginEditingHome];
        }
        if (_dragID) {
            _proxy.center = CGPointMake(p.x + _grab.x, p.y + _grab.y);
            [self dragTo:p];
        }
    } else {
        _pressed = nil;
        if (!_dragID) return;
        NSString *dragged = _dragID, *target = _mergeID;
        [self setMerge:nil];
        BOOL drop = !target && _dropValid && g.state == UIGestureRecognizerStateEnded;
        _dropValid = NO;
        [_marker removeFromSuperview];
        [_dragTimer invalidate];
        _dragTimer = nil;
        _dragID = nil;
        [_proxy removeFromSuperview];
        _proxy = nil;
        _pages.scrollEnabled = YES;
        if (target && g.state == UIGestureRecognizerStateEnded) [self merge:dragged into:target];
        if (drop) [self place:dragged];
        [self save];
        [self arrange:YES];
    }
}

- (void)dragTick { if (_dragID) [self dragTo:_dragPoint]; }

- (void)setMerge:(NSString *)target {
    if (_mergeID == target || [_mergeID isEqualToString:target]) return;
    UIView *old = _mergeID ? _views[_mergeID] : nil, *new = target ? _views[target] : nil;
    _mergeID = target;
    [UIView animateWithDuration:0.15 animations:^{
        old.transform = CGAffineTransformIdentity;
        new.transform = CGAffineTransformMakeScale(1.22, 1.22);
    }];
}
// 指がアイコンの中央にあれば「重ねる」
- (BOOL)canMergeOnto:(NSString *)target at:(CGPoint)p {
    if ([_dragID hasPrefix:@"@"] || !target || [target isEqualToString:_dragID]) return NO;
    if ([target hasPrefix:@"@"] && ![target hasPrefix:@"@f:"]) return NO;
    UIView *v = _views[target];
    if (!v.superview) return NO;
    CGPoint c = [v.superview convertPoint:v.center toView:self];
    if (v.superview == _pages) c.y -= 11;
    return hypot(p.x - c.x, p.y - c.y) < 30;
}
// 同じ場所に少し留まってから並べ替える(重ねる前に相手が逃げないように)
- (BOOL)dwell:(NSString *)key {
    if (![key isEqualToString:_hoverKey]) { _hoverKey = key; _hoverSince = CACurrentMediaTime(); return NO; }
    return CACurrentMediaTime() - _hoverSince > 0.35;
}

// 指を離した場所へ置く。重なる物があれば元の場所と入れ替える
- (void)place:(NSString *)f {
    NSMutableDictionary *pos = self.positions;
    NSString *old = [_order containsObject:f] ? pos[f] : nil;
    [_dockIDs removeObject:f];
    if (![_order containsObject:f]) [_order addObject:f];
    NSInteger w, h;
    [self sizeOf:f width:&w height:&h];
    NSMutableSet *hit = [NSMutableSet set];
    for (NSString *k in [self cellsAtPage:_dropP row:_dropR col:_dropC width:w height:h])
        if (_cells[k] && ![_cells[k] isEqualToString:f]) [hit addObject:_cells[k]];
    for (NSString *o in hit) [pos removeObjectForKey:o];
    pos[f] = [NSString stringWithFormat:@"%ld,%ld,%ld", (long)_dropP, (long)_dropR, (long)_dropC];
    if (hit.count == 1 && old) {
        NSInteger ow, oh;
        [self sizeOf:hit.anyObject width:&ow height:&oh];
        if (ow == w && oh == h) pos[hit.anyObject] = old;
    }
    self.positions = pos;
}

- (void)dragTo:(CGPoint)p {
    _dragPoint = p;
    CGFloat W = self.bounds.size.width;
    NSInteger page = lround(_pages.contentOffset.x / W);
    BOOL overDock = p.y > _dock.frame.origin.y - 10;
    if (!overDock && (p.x < 26 || p.x > W - 26) && CACurrentMediaTime() - _lastFlip > 0.8) {
        NSInteger next = page + (p.x < 26 ? -1 : 1);
        if (next >= 0 && next < _homePages) {
            _lastFlip = CACurrentMediaTime();
            _dropValid = NO;
            _marker.hidden = YES;
            [_pages setContentOffset:CGPointMake(next * W, 0) animated:YES];
            return;
        }
    }
    NSString *f = _dragID;
    if (overDock) {
        _dropValid = NO;
        _marker.hidden = YES;
        for (NSString *d in _dockIDs)
            if ([self canMergeOnto:d at:p]) { [self setMerge:d]; return; }
        [self setMerge:nil];
        if ([f hasPrefix:@"@w:"] || CACurrentMediaTime() - _lastMove < 0.3) return;
        BOOL inDock = [_dockIDs containsObject:f];
        if (!inDock && _dockIDs.count >= 4) return;
        CGFloat x = [self convertPoint:p toView:_dock].x, dw = _dock.bounds.size.width / 4;
        NSInteger n = _dockIDs.count + (inDock ? 0 : 1);
        NSInteger i = floor((x - (_dock.bounds.size.width - dw * n) / 2) / dw);
        i = MAX(0, MIN(n - 1, i));
        if (inDock && [_dockIDs indexOfObject:f] == (NSUInteger)i) return;
        if (![self dwell:[NSString stringWithFormat:@"dock%ld", (long)i]]) return;
        [_order removeObject:f];
        [_dockIDs removeObject:f];
        [_dockIDs insertObject:f atIndex:i];
        _lastMove = CACurrentMediaTime();
        [self arrange:YES];
        return;
    }
    CGPoint q = [self convertPoint:p toView:_pages];
    NSInteger fx = floor((q.x - page * W - self.insets.left - 8) / _cellW), fy = floor((q.y - 10) / _rowH);
    NSString *target = _cells[[NSString stringWithFormat:@"%ld,%ld,%ld", (long)page, (long)fy, (long)fx]];
    if ([self canMergeOnto:target at:p]) {
        [self setMerge:target];
        _dropValid = NO;
        _marker.hidden = YES;
        return;
    }
    [self setMerge:nil];
    // 運んでいる物の中心がある場所を置き先にする
    NSInteger w, h;
    [self sizeOf:f width:&w height:&h];
    CGPoint c = [self convertPoint:CGPointMake(p.x + _grab.x, p.y + _grab.y + ([f hasPrefix:@"@w:"] ? 0 : 11)) toView:_pages];
    NSInteger col = floor((c.x - page * W - self.insets.left - 8) / _cellW - (w - 1) / 2.0);
    NSInteger row = floor((c.y - 10) / _rowH - (h - 1) / 2.0);
    _dropP = MIN(page, _homePages - 1);
    _dropC = MAX(0, MIN(_cols - w, col));
    _dropR = MAX(0, MIN(_rows - h, row));
    _dropValid = YES;
    if (!_marker) {
        _marker = [UIView new];
        _marker.userInteractionEnabled = NO;
        _marker.backgroundColor = [UIColor colorWithWhite:1 alpha:0.18];
        _marker.layer.cornerRadius = 18;
    }
    CGFloat mw = w == 1 ? 72 : w * _cellW, mh = h == 1 ? 72 : MIN(h * _rowH - 10, _cellW * 2 - 20);
    _marker.frame = CGRectMake(_dropP * W + self.insets.left + 8 + _dropC * _cellW + (w * _cellW - mw) / 2,
                               _dropR * _rowH + 10 + (h == 1 ? -3 : 0), mw, mh);
    _marker.hidden = NO;
    if (_marker.superview != _pages) [_pages insertSubview:_marker atIndex:0];
}

#pragma mark Launch

- (NSURL *)launchURL:(NSString *)folder {
    NSString *scheme = @"livecontainer";
    for (NSDictionary *t in [NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleURLTypes"])
        for (NSString *s in t[@"CFBundleURLSchemes"])
            if ([s hasPrefix:@"livecontainer"]) scheme = s;
    NSURLComponents *c = [NSURLComponents new];
    c.scheme = scheme;
    c.host = @"livecontainer-launch";
    c.queryItems = @[[NSURLQueryItem queryItemWithName:@"bundle-name" value:folder]];
    return c.URL;
}

- (void)launch:(LCHSIcon *)icon {
    if (_editing && (icon.superview == _pages || icon.superview == _dock.contentView)) return;
    [self endEditing:YES];
    if ([icon.app.folder isEqualToString:kSettingsID]) { [self openSettingsFrom:icon]; return; }
    if ([icon.app.folder hasPrefix:@"@f:"]) { [self setOrigin:icon]; [self openGroup:icon.app.folder]; return; }
    [self closeFolder];
    LCHSApp *app = icon.app;
    if (self.focusRunning && self.focusRunning(app.folder)) return;
    NSDictionary *lc = [NSDictionary dictionaryWithContentsOfFile:[app.path stringByAppendingPathComponent:@"LCAppInfo.plist"]];
    NSString *uuid = lc[@"LCDataUUID"];
    Class utils = NSClassFromString(@"LCUtils"), infoCls = NSClassFromString(@"LCAppInfo");
    // 直接マルチタスク起動する。初回起動(コンテナ未作成)と JIT/32bit は本体の手順に任せる
    BOOL classicOnly = [app.name.lowercaseString containsString:@"youtube"] || [app.name.lowercaseString containsString:@"twitch"];
    BOOL direct = !classicOnly && [UD boolForKey:kForce] && uuid.length && ![lc[@"isJITNeeded"] boolValue] && ![lc[@"is32bit"] boolValue] &&
        [utils respondsToSelector:@selector(launchMultitaskGuestApp:completionHandler:)] && infoCls;
    if (!direct) {
        if (classicOnly) {
            BOOL prev = [UD boolForKey:kMultiKey];
            [UD setBool:NO forKey:kMultiKey];
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                [UD setBool:prev forKey:kMultiKey];
            });
        }
        [UIApplication.sharedApplication openURL:[self launchURL:app.folder] options:@{} completionHandler:nil];
        if (self.onLaunch) self.onLaunch();
        return;
    }
    __weak typeof(self) me = self;
    __weak LCHSIcon *from = icon;
    void (^go)(void) = ^{
        [me splashFrom:from icon:app.icon];
        id appInfo = [[infoCls alloc] initWithBundlePath:app.path];
        [appInfo patchExecAndSignIfNeedWithCompletionHandler:^(BOOL ok, NSString *err) {
            dispatch_async(dispatch_get_main_queue(), ^{
                (void)appInfo; // 署名が終わるまで保持
                if (!ok) { [me showError:err ?: L(@"署名に失敗しました")]; return; }
                [UD setObject:app.folder forKey:@"selected"];
                [UD setObject:uuid forKey:@"selectedContainer"];
                [(id)utils launchMultitaskGuestApp:app.name completionHandler:^(NSNumber *pid, NSError *e) {
                    if (e) dispatch_async(dispatch_get_main_queue(), ^{ [me showError:e.localizedDescription]; });
                }];
                if (me.onLaunch) me.onLaunch();
            });
        } progressHandler:^(NSProgress *pr) {} forceSign:NO];
    };
    if (!app.locked) { go(); return; }
    LAContext *ctx = [LAContext new];
    [ctx evaluatePolicy:LAPolicyDeviceOwnerAuthentication localizedReason:[NSString stringWithFormat:L(@"%@ を開く"), app.name] reply:^(BOOL ok, NSError *e) {
        if (ok) dispatch_async(dispatch_get_main_queue(), go);
    }];
}

// 押したアイコンが画面いっぱいに広がり、アプリの窓が出た頃に消える
- (void)splashFrom:(LCHSIcon *)icon icon:(UIImage *)image {
    UIWindow *w = self.window;
    if (!w || !icon.image.window) return;
    CGRect from = [icon.image convertRect:icon.image.bounds toView:w];
    UIView *v = [[UIView alloc] initWithFrame:from];
    v.backgroundColor = UIColor.blackColor;
    v.layer.cornerRadius = 15;
    v.layer.cornerCurve = kCACornerCurveContinuous;
    v.clipsToBounds = YES;
    v.userInteractionEnabled = NO;
    UIImageView *iv = [[UIImageView alloc] initWithImage:image];
    iv.frame = v.bounds;
    iv.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin |
        UIViewAutoresizingFlexibleTopMargin | UIViewAutoresizingFlexibleBottomMargin;
    iv.layer.cornerRadius = 15;
    iv.clipsToBounds = YES;
    [v addSubview:iv];
    [w addSubview:v];
    CGRect full = w.bounds;
    full.size.height -= LCHSBarReserved(w);
    [UIView animateWithDuration:0.45 delay:0 usingSpringWithDamping:0.88 initialSpringVelocity:0 options:UIViewAnimationOptionAllowUserInteraction animations:^{
        v.frame = full;
        v.layer.cornerRadius = 0;
        iv.frame = CGRectMake((full.size.width - 96) / 2, (full.size.height - 96) / 2, 96, 96);
        iv.layer.cornerRadius = 22;
    } completion:nil];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [UIView animateWithDuration:0.3 animations:^{ v.alpha = 0; } completion:^(BOOL f) { [v removeFromSuperview]; }];
    });
}

// ホームに戻った時、アイコンが手前から順に集まる
- (void)animateInFromFirstPage:(BOOL)first {
    [self layoutIfNeeded];
    if (first) [_pages setContentOffset:CGPointZero animated:NO];
    CGFloat W = MAX(1, self.bounds.size.width);
    NSInteger page = lround(_pages.contentOffset.x / W), n = 0;
    CGPoint mid = CGPointMake(self.bounds.size.width / 2, self.bounds.size.height / 2);
    for (NSString *iid in [_order arrayByAddingObjectsFromArray:_dockIDs]) {
        LCHSItem *v = _views[iid];
        if (!v.superview) continue;
        if (v.superview == _pages && (NSInteger)floor(v.center.x / W) != page) continue;
        CGPoint c = [v.superview convertPoint:v.center toView:self];
        v.transform = CGAffineTransformConcat(CGAffineTransformMakeScale(1.5, 1.5),
                                              CGAffineTransformMakeTranslation((c.x - mid.x) * 0.35, (c.y - mid.y) * 0.35));
        v.alpha = 0;
        [UIView animateWithDuration:0.5 delay:MIN(n++, 30) * 0.012 usingSpringWithDamping:0.8 initialSpringVelocity:0
                            options:UIViewAnimationOptionAllowUserInteraction animations:^{
            v.transform = CGAffineTransformIdentity;
            v.alpha = 1;
        } completion:nil];
    }
}

- (void)showError:(NSString *)msg {
    UIAlertController *al = [UIAlertController alertControllerWithTitle:L(@"失敗しました") message:msg preferredStyle:UIAlertControllerStyleAlert];
    [al addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
    [LCHSTopVC(self) presentViewController:al animated:YES completion:nil];
}

- (void)removeID:(NSString *)iid {
    if ([iid isEqualToString:kSettingsID]) return;
    if ([iid hasPrefix:@"@f:"]) { [self dissolveGroup:iid]; return; }
    if (![iid hasPrefix:@"@w:"]) {
        NSMutableArray *removed = [([UD stringArrayForKey:kRemoved] ?: @[]) mutableCopy];
        [removed addObject:iid];
        [UD setObject:removed forKey:kRemoved];
    }
    [_order removeObject:iid];
    [_dockIDs removeObject:iid];
    [self save];
    [self arrange:YES];
}
- (void)removeTapped:(UIButton *)b { [self removeID:((LCHSItem *)b.superview).itemID]; }

- (void)addToHome:(LCHSApp *)app dock:(BOOL)dock {
    NSMutableArray *removed = [([UD stringArrayForKey:kRemoved] ?: @[]) mutableCopy];
    [removed removeObject:app.folder];
    [UD setObject:removed forKey:kRemoved];
    [_order removeObject:app.folder];
    [_dockIDs removeObject:app.folder];
    for (NSString *fid in _groups.allKeys) {
        if (![_groups[fid][@"apps"] containsObject:app.folder]) continue;
        NSMutableArray *apps = [_groups[fid][@"apps"] mutableCopy];
        [apps removeObject:app.folder];
        _groups[fid][@"apps"] = apps;
        [self tidyGroup:fid];
    }
    [(dock ? _dockIDs : _order) addObject:app.folder];
    [self save];
    [self arrange:YES];
}

#pragma mark App library

- (LCHSIcon *)libraryIcon:(LCHSApp *)app side:(CGFloat)side label:(BOOL)label {
    LCHSIcon *v = [[LCHSIcon alloc] initWithApp:app];
    v.side = side;
    v.label.hidden = !label;
    [v addTarget:self action:@selector(launch:) forControlEvents:UIControlEventTouchUpInside];
    [v addInteraction:[[UIContextMenuInteraction alloc] initWithDelegate:self]];
    return v;
}

- (BOOL)textFieldShouldReturn:(UITextField *)t { [t resignFirstResponder]; return YES; }

- (void)buildLibrary {
    CGFloat W = self.bounds.size.width, H = _pages.bounds.size.height;
    UIEdgeInsets in = self.insets;
    if (W < 1) return;
    CGFloat inner = MIN(W - in.left - in.right - 40, 720), x0 = (W - inner) / 2;
    _search.frame = CGRectMake(x0, 6, inner, 48);
    _libScroll.frame = CGRectMake(0, 66, W, H - 66);
    [_libScroll.subviews makeObjectsPerformSelector:@selector(removeFromSuperview)];

    NSString *q = _search.text;
    if (q.length) { // 検索結果は一覧表示
        CGFloat y = 0;
        for (LCHSApp *a in _apps) {
            if (![a.name localizedStandardContainsString:q]) continue;
            UIView *row = [[UIView alloc] initWithFrame:CGRectMake(x0, y, inner, 62)];
            LCHSIcon *v = [self libraryIcon:a side:46 label:NO];
            v.frame = CGRectMake(0, 8, 46, 46);
            UIButton *name = [UIButton buttonWithType:UIButtonTypeSystem];
            [name setTitle:a.name forState:UIControlStateNormal];
            name.tintColor = UIColor.whiteColor;
            name.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeft;
            name.frame = CGRectMake(60, 8, inner - 60, 46);
            __weak LCHSIcon *wv = v;
            [name addAction:[UIAction actionWithHandler:^(UIAction *x) { [wv sendActionsForControlEvents:UIControlEventTouchUpInside]; }] forControlEvents:UIControlEventTouchUpInside];
            [row addSubview:v];
            [row addSubview:name];
            [_libScroll addSubview:row];
            y += 62;
        }
        _libScroll.contentSize = CGSizeMake(W, y + 20);
        return;
    }

    NSMutableArray *titles = [NSMutableArray array], *groups = [NSMutableArray array];
    NSArray *recent = [_apps sortedArrayUsingComparator:^NSComparisonResult(LCHSApp *a, LCHSApp *b) { return [b.added compare:a.added]; }];
    if (recent.count) {
        [titles addObject:L(@"最近追加した項目")];
        [groups addObject:[recent subarrayWithRange:NSMakeRange(0, MIN(7, recent.count))]];
    }
    NSMutableDictionary<NSString *, NSMutableArray *> *cats = [NSMutableDictionary dictionary];
    for (LCHSApp *a in _apps) {
        if (!cats[a.category]) cats[a.category] = [NSMutableArray array];
        [cats[a.category] addObject:a];
    }
    for (NSString *k in [cats.allKeys sortedArrayUsingComparator:^NSComparisonResult(NSString *a, NSString *b) {
            if ([a isEqualToString:L(@"その他")]) return NSOrderedDescending;
            if ([b isEqualToString:L(@"その他")]) return NSOrderedAscending;
            NSUInteger na = cats[a].count, nb = cats[b].count;
            return na > nb ? NSOrderedAscending : na < nb ? NSOrderedDescending : [a compare:b];
        }]) {
        [titles addObject:k];
        [groups addObject:cats[k]];
    }

    NSInteger cols = MAX(2, (NSInteger)(inner / 230));
    CGFloat gap = 20, tile = (inner - gap * (cols - 1)) / cols;
    CGFloat pad = tile * 0.08, cell = (tile - pad * 3) / 2;
    for (NSInteger i = 0; i < (NSInteger)groups.count; i++) {
        NSArray<LCHSApp *> *list = groups[i];
        NSString *title = titles[i];
        CGFloat x = x0 + (i % cols) * (tile + gap), y = (i / cols) * (tile + 40);
        UIView *box = [[UIView alloc] initWithFrame:CGRectMake(x, y, tile, tile)];
        box.backgroundColor = [UIColor colorWithWhite:0 alpha:0.48];
        box.layer.cornerRadius = tile * 0.17;
        box.layer.cornerCurve = kCACornerCurveContinuous;
        NSInteger big = list.count > 4 ? 3 : list.count;
        for (NSInteger k = 0; k < big; k++) {
            LCHSIcon *v = [self libraryIcon:list[k] side:cell label:NO];
            v.frame = CGRectMake(pad + (k % 2) * (cell + pad), pad + (k / 2) * (cell + pad), cell, cell);
            [box addSubview:v];
        }
        __weak typeof(self) me = self;
        void (^open)(UIAction *) = ^(UIAction *a) { [me setOrigin:a.sender]; [me openFolder:title apps:list group:nil]; };
        if (list.count > 4) { // 右下は小アイコン4つ。タップでフォルダを開く
            UIButton *more = [UIButton buttonWithType:UIButtonTypeCustom];
            more.frame = CGRectMake(pad * 2 + cell, pad * 2 + cell, cell, cell);
            more.accessibilityLabel = [NSString stringWithFormat:L(@"%@をすべて表示"), title];
            CGFloat s = (cell - 8) / 2;
            for (NSInteger k = 0; k < MIN(4, (NSInteger)list.count - 3); k++) {
                UIImageView *m = [[UIImageView alloc] initWithImage:list[k + 3].icon];
                m.frame = CGRectMake((k % 2) * (s + 8), (k / 2) * (s + 8), s, s);
                m.layer.cornerRadius = s * 0.225;
                m.clipsToBounds = YES;
                [more addSubview:m];
            }
            [more addAction:[UIAction actionWithHandler:open] forControlEvents:UIControlEventTouchUpInside];
            [box addSubview:more];
        }
        [_libScroll addSubview:box];
        UIButton *t = [UIButton buttonWithType:UIButtonTypeSystem];
        [t setTitle:title forState:UIControlStateNormal];
        t.tintColor = UIColor.whiteColor;
        t.titleLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightMedium];
        t.frame = CGRectMake(x, y + tile + 2, tile, 24);
        [t addAction:[UIAction actionWithHandler:open] forControlEvents:UIControlEventTouchUpInside];
        [_libScroll addSubview:t];
    }
    _libScroll.contentSize = CGSizeMake(W, ((groups.count + cols - 1) / cols) * (tile + 40) + 40);
}

// 中央のパネルで開く。ホームのフォルダは正方形、ライブラリの項目は横長
- (void)openFolder:(NSString *)title apps:(NSArray<LCHSApp *> *)apps group:(NSString *)fid {
    [self closeFolder];
    UIView *f = [[UIView alloc] initWithFrame:self.bounds];
    UIEdgeInsets in = self.insets;
    CGFloat W = f.bounds.size.width, H = f.bounds.size.height, avail = W - in.left - in.right;
    UIVisualEffectView *dim = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterialDark]];
    dim.frame = f.bounds;
    dim.userInteractionEnabled = NO;
    [f addSubview:dim];
    UIButton *bg = [UIButton buttonWithType:UIButtonTypeCustom];
    bg.frame = f.bounds;
    bg.accessibilityLabel = L(@"閉じる");
    [bg addTarget:self action:@selector(closeFolder) forControlEvents:UIControlEventTouchUpInside];
    [f addSubview:bg];

    CGFloat pw, ph;
    NSInteger cols;
    if (fid) {
        pw = MIN(avail - 48, MIN((H - in.top) * 0.62, 340));
        ph = pw;
        cols = 3;
    } else {
        pw = MIN(avail - 24, 560);
        ph = MIN((H - in.top) * 0.6, MIN(pw * 0.65, 300));
        cols = MAX(4, (NSInteger)(pw / 90));
    }
    CGFloat top = MAX(in.top + 60, (H - ph) / 2);
    UILabel *l = [[UILabel alloc] initWithFrame:CGRectMake((W - pw) / 2 + 40, top - 52, pw - 80, 40)];
    l.text = title;
    l.textColor = UIColor.whiteColor;
    l.font = [UIFont systemFontOfSize:26 weight:UIFontWeightBold];
    l.textAlignment = NSTextAlignmentCenter;
    l.adjustsFontSizeToFitWidth = YES;
    [f addSubview:l];
    UIVisualEffectView *panel = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThinMaterial]];
    panel.frame = CGRectMake((W - pw) / 2, top, pw, ph);
    panel.layer.cornerRadius = 36;
    panel.layer.cornerCurve = kCACornerCurveContinuous;
    panel.clipsToBounds = YES;
    [f addSubview:panel];
    UIScrollView *s = [[UIScrollView alloc] initWithFrame:panel.bounds];
    s.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    [panel.contentView addSubview:s];
    CGFloat cw = (pw - 16) / cols;
    for (NSInteger i = 0; i < (NSInteger)apps.count; i++) {
        LCHSIcon *v = [self libraryIcon:apps[i] side:62 label:YES];
        v.frame = CGRectMake(8 + (i % cols) * cw, (i / cols) * 98 + 18, cw, 84);
        v.accessibilityIdentifier = fid; // 長押しメニューを「フォルダ内」用にする
        [s addSubview:v];
    }
    s.contentSize = CGSizeMake(pw, ((apps.count + cols - 1) / cols) * 98 + 26);
    if (fid) {
        UIButton *rename = [UIButton buttonWithType:UIButtonTypeSystem];
        rename.frame = CGRectMake((W + pw) / 2 - 40, top - 52, 40, 40);
        rename.tintColor = UIColor.whiteColor;
        rename.accessibilityLabel = L(@"フォルダ名を変更");
        [rename setImage:[UIImage systemImageNamed:@"pencil"] forState:UIControlStateNormal];
        __weak typeof(self) me = self;
        [rename addAction:[UIAction actionWithHandler:^(UIAction *a) { [me renameGroup:fid]; }] forControlEvents:UIControlEventTouchUpInside];
        [f addSubview:rename];
    }
    _folder = f;
    [self addSubview:f];
    _panel = panel;
    f.alpha = 0;
    panel.transform = [self collapsedPanel:panel];
    [UIView animateWithDuration:0.4 delay:0 usingSpringWithDamping:0.8 initialSpringVelocity:0 options:UIViewAnimationOptionAllowUserInteraction animations:^{
        f.alpha = 1;
        panel.transform = CGAffineTransformIdentity;
    } completion:nil];
}
- (CGAffineTransform)collapsedPanel:(UIView *)panel {
    CGPoint from = CGPointEqualToPoint(_origin, CGPointZero) ? panel.center : _origin;
    return CGAffineTransformConcat(CGAffineTransformMakeScale(0.2, 0.2),
                                   CGAffineTransformMakeTranslation(from.x - panel.center.x, from.y - panel.center.y));
}
- (void)closeFolder {
    UIView *f = _folder, *panel = _panel;
    _folder = nil;
    _panel = nil;
    if (!f) return;
    f.userInteractionEnabled = NO;
    CGAffineTransform to = [self collapsedPanel:panel];
    [UIView animateWithDuration:0.22 delay:0 options:UIViewAnimationOptionCurveEaseIn animations:^{
        panel.transform = to;
        f.alpha = 0;
    } completion:^(BOOL done) { [f removeFromSuperview]; }];
}

- (UIContextMenuConfiguration *)contextMenuInteraction:(UIContextMenuInteraction *)i configurationForMenuAtLocation:(CGPoint)p {
    LCHSApp *app = ((LCHSIcon *)i.view).app;
    __weak typeof(self) me = self;
    NSString *fid = i.view.accessibilityIdentifier;
    if ([fid hasPrefix:@"@f:"])
        return [UIContextMenuConfiguration configurationWithIdentifier:nil previewProvider:nil actionProvider:^UIMenu *(NSArray *s) {
            UIAction *out = [UIAction actionWithTitle:L(@"フォルダから出す") image:[UIImage systemImageNamed:@"arrow.up.forward.square"] identifier:nil handler:^(UIAction *a) { [me takeOut:app.folder from:fid]; }];
            UIAction *info = [UIAction actionWithTitle:L(@"アプリ情報 (Bundle ID)") image:[UIImage systemImageNamed:@"info.circle"] identifier:nil handler:^(UIAction *a) { LCHSShowInfo(app, me); }];
            return [UIMenu menuWithTitle:app.name children:@[info, out]];
        }];
    return [UIContextMenuConfiguration configurationWithIdentifier:nil previewProvider:nil actionProvider:^UIMenu *(NSArray *s) {
        UIAction *home = [UIAction actionWithTitle:L(@"ホーム画面に追加") image:[UIImage systemImageNamed:@"plus.square"] identifier:nil handler:^(UIAction *a) { [me addToHome:app dock:NO]; }];
        UIAction *dock = [UIAction actionWithTitle:L(@"Dock に追加") image:[UIImage systemImageNamed:@"dock.rectangle"] identifier:nil handler:^(UIAction *a) { [me addToHome:app dock:YES]; }];
        if ([me dockIsFull]) dock.attributes = UIMenuElementAttributesDisabled;
        UIAction *info = [UIAction actionWithTitle:L(@"アプリ情報 (Bundle ID)") image:[UIImage systemImageNamed:@"info.circle"] identifier:nil handler:^(UIAction *a) { LCHSShowInfo(app, me); }];
        return [UIMenu menuWithTitle:app.name children:@[info, home, dock]];
    }];
}
- (BOOL)dockIsFull { return _dockIDs.count >= 4; }

#pragma mark Wallpaper

- (void)pickWallpaper {
    _pickingWidget = NO;
    [self presentPicker];
}
- (void)presentPicker {
    PHPickerConfiguration *c = [PHPickerConfiguration new];
    c.filter = PHPickerFilter.imagesFilter;
    PHPickerViewController *p = [[PHPickerViewController alloc] initWithConfiguration:c];
    p.delegate = self;
    [LCHSTopVC(self) presentViewController:p animated:YES completion:nil];
}
- (void)pickVideo {
    UIAlertController *al = [UIAlertController alertControllerWithTitle:L(@"動画の壁紙") message:nil preferredStyle:UIAlertControllerStyleAlert];
    __weak typeof(self) me = self;
    [al addAction:[UIAlertAction actionWithTitle:L(@"写真ライブラリから") style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        PHPickerConfiguration *c = [PHPickerConfiguration new];
        c.filter = PHPickerFilter.videosFilter;
        c.preferredAssetRepresentationMode = PHPickerConfigurationAssetRepresentationModeCurrent;
        PHPickerViewController *p = [[PHPickerViewController alloc] initWithConfiguration:c];
        p.delegate = me;
        [LCHSTopVC(me) presentViewController:p animated:YES completion:nil];
    }]];
    [al addAction:[UIAlertAction actionWithTitle:L(@"ファイルから") style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        UIDocumentPickerViewController *p = [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[UTTypeMovie] asCopy:YES];
        p.delegate = me;
        [LCHSTopVC(me) presentViewController:p animated:YES completion:nil];
    }]];
    [al addAction:[UIAlertAction actionWithTitle:L(@"キャンセル") style:UIAlertActionStyleCancel handler:nil]];
    [LCHSTopVC(self) presentViewController:al animated:YES completion:nil];
}
- (void)picker:(PHPickerViewController *)picker didFinishPicking:(NSArray<PHPickerResult *> *)results {
    [picker dismissViewControllerAnimated:YES completion:nil];
    NSItemProvider *item = results.firstObject.itemProvider;
    if ([item hasItemConformingToTypeIdentifier:UTTypeMovie.identifier]) {
        // このブロックを抜けると一時ファイルは消えるので、ここでコピーする
        [item loadFileRepresentationForTypeIdentifier:UTTypeMovie.identifier completionHandler:^(NSURL *url, NSError *e) {
            NSString *name = url ? [self storeVideo:url] : nil;
            dispatch_async(dispatch_get_main_queue(), ^{
                if (name) [self useVideo:name];
                else [self showError:e.localizedDescription ?: L(@"動画を読み込めませんでした")];
            });
        }];
        return;
    }
    if (![item canLoadObjectOfClass:UIImage.class]) return;
    [item loadObjectOfClass:UIImage.class completionHandler:^(id<NSItemProviderReading> obj, NSError *e) {
        UIImage *img = (UIImage *)obj;
        if (!img) return;
        dispatch_async(dispatch_get_main_queue(), ^{
            if (self->_pickingWidget) {
                [UIImageJPEGRepresentation(img, 0.85) writeToFile:[LCHSDocs() stringByAppendingPathComponent:@"LCHomeScreen-widgetphoto.jpg"] atomically:YES];
                [self reload];
            } else {
                [self removeVideo];
                [UIImageJPEGRepresentation(img, 0.9) writeToFile:self.wallpaperPath atomically:YES];
                self->_wall.image = img;
            }
        });
    }];
}
- (void)resetWallpaper {
    [self removeVideo];
    [NSFileManager.defaultManager removeItemAtPath:self.wallpaperPath error:nil];
    _wall.image = nil;
}

#pragma mark Video wallpaper

- (NSString *)storeVideo:(NSURL *)src {
    NSString *ext = src.pathExtension.length ? src.pathExtension.lowercaseString : @"mov";
    // 毎回別の名前にして、コピーに失敗しても今の壁紙が残るようにする
    NSString *name = [NSString stringWithFormat:@"LCHomeScreen-video-%u.%@", arc4random(), ext];
    NSURL *dst = [NSURL fileURLWithPath:[LCHSDocs() stringByAppendingPathComponent:name]];
    return [NSFileManager.defaultManager copyItemAtURL:src toURL:dst error:nil] ? name : nil;
}
- (void)useVideo:(NSString *)name {
    [self removeVideo];
    [UD setObject:name forKey:kVideo];
    [self loadVideo];
}
- (void)stopVideo {
    [NSNotificationCenter.defaultCenter removeObserver:self name:AVPlayerItemDidPlayToEndTimeNotification object:nil];
    if (_timeObserver) [_player removeTimeObserver:_timeObserver];
    _timeObserver = nil;
    [_player pause];
    _player = nil;
    [_videoView.layer.sublayers.copy makeObjectsPerformSelector:@selector(removeFromSuperlayer)];
    _videoView.hidden = YES;
}
- (void)removeVideo {
    [self stopVideo];
    NSString *name = [UD stringForKey:kVideo];
    if (name) [NSFileManager.defaultManager removeItemAtPath:[LCHSDocs() stringByAppendingPathComponent:name] error:nil];
    [UD removeObjectForKey:kVideo];
}
// 音声トラックを外して読む(他のアプリの音を止めないように)
- (void)loadVideo {
    [self stopVideo];
    NSString *name = [UD stringForKey:kVideo];
    if (!name) return;
    NSString *path = [LCHSDocs() stringByAppendingPathComponent:name];
    AVURLAsset *asset = [AVURLAsset URLAssetWithURL:[NSURL fileURLWithPath:path] options:nil];
    __weak typeof(self) me = self;
    [asset loadTracksWithMediaType:AVMediaTypeVideo completionHandler:^(NSArray<AVAssetTrack *> *tracks, NSError *e) {
        dispatch_async(dispatch_get_main_queue(), ^{ [me startVideo:tracks.firstObject name:name]; });
    }];
}
- (void)startVideo:(AVAssetTrack *)track name:(NSString *)name {
    if (![name isEqualToString:[UD stringForKey:kVideo]] || _player || !track) return;
    AVMutableComposition *comp = [AVMutableComposition composition];
    AVMutableCompositionTrack *t = [comp addMutableTrackWithMediaType:AVMediaTypeVideo preferredTrackID:kCMPersistentTrackID_Invalid];
    if (![t insertTimeRange:track.timeRange ofTrack:track atTime:kCMTimeZero error:nil]) return;
    t.preferredTransform = track.preferredTransform;
    double duration = CMTimeGetSeconds(comp.duration), fade = MIN(1.0, duration / 2);
    if (!(duration > 0)) return;
    AVPlayerItem *item = [AVPlayerItem playerItemWithAsset:comp];
    _player = [AVPlayer playerWithPlayerItem:item];
    _player.muted = YES;
    _player.allowsExternalPlayback = NO;
    _player.preventsDisplaySleepDuringVideoPlayback = NO;
    _player.actionAtItemEnd = AVPlayerActionAtItemEndPause;
    AVPlayerLayer *layer = [AVPlayerLayer playerLayerWithPlayer:_player];
    layer.videoGravity = AVLayerVideoGravityResizeAspectFill;
    layer.frame = _videoView.bounds;
    layer.opacity = 0;
    [_videoView.layer addSublayer:layer];
    _videoView.hidden = NO;
    // 先頭の1秒でフェードイン、末尾の1秒でフェードアウト
    __weak AVPlayerLayer *wl = layer;
    _timeObserver = [_player addPeriodicTimeObserverForInterval:CMTimeMake(1, 30) queue:dispatch_get_main_queue() usingBlock:^(CMTime time) {
        double now = CMTimeGetSeconds(time);
        [CATransaction begin];
        [CATransaction setDisableActions:YES];
        wl.opacity = MAX(0, MIN(1, MIN(now, duration - now) / fade));
        [CATransaction commit];
    }];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(videoEnded:) name:AVPlayerItemDidPlayToEndTimeNotification object:item];
    if (_videoActive) [_player play];
}
- (void)videoEnded:(NSNotification *)n {
    __weak typeof(self) me = self;
    [_player seekToTime:kCMTimeZero completionHandler:^(BOOL done) {
        dispatch_async(dispatch_get_main_queue(), ^{ [me resumeVideo]; });
    }];
}
- (void)resumeVideo { if (_videoActive && _player.rate == 0) [_player play]; }
// 見えていない間は止める
- (void)setVideoActive:(BOOL)on {
    _videoActive = on;
    if (on) [self resumeVideo];
    else if (_player.rate != 0) [_player pause];
}
@end

#pragma mark - Controller (home button / switcher)

@interface LCHSController : NSObject <UIScrollViewDelegate>
@end

@implementation LCHSController {
    LCHSHomeView *_home;
    UIView *_pill, *_switcher;
    __weak UIWindow *_window;
    BOOL _homeWanted;
    NSMutableDictionary<NSString *, UIView *> *_shots; // データUUID → 直近の画面
    UIScrollView *_cardScroll;
    UIImageView *_headIcon;
    UILabel *_headName;
    NSArray<UIView *> *_cardWins;
    NSArray<LCHSApp *> *_cardApps;
    NSMutableArray<UIView *> *_cards;
    NSMutableSet<NSString *> *_backObserved;
    BOOL _sizeHooked;
    UIButton *_toggle;
    UIView *_curtain;
    NSHashTable<UIView *> *_closing, *_insetSent;
    NSTimeInterval _lastHomeTap;
    CGFloat _cardStep;
}

- (UIView *)windowHost {
    for (NSString *n in @[@"MultitaskDockManager", @"LiveContainerSwiftUI.MultitaskDockManager"]) {
        Class c = NSClassFromString(n);
        if ([c respondsToSelector:@selector(shared)]) {
            id m = [c shared];
            if ([m respondsToSelector:@selector(windowHostingView)]) return [m windowHostingView];
        }
    }
    return nil;
}

- (instancetype)init {
    self = [super init];
    _homeWanted = [UD boolForKey:kLaunchHome]; // 設定がオンなら起動直後から独自ホーム
    _shots = [NSMutableDictionary dictionary];
    _backObserved = [NSMutableSet set];
    _closing = [NSHashTable weakObjectsHashTable];
    _insetSent = [NSHashTable weakObjectsHashTable];
    [NSTimer scheduledTimerWithTimeInterval:0.5 target:self selector:@selector(attach) userInfo:nil repeats:YES];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(barOffsetChanged) name:kBarChanged object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(languageChanged) name:kLangChanged object:nil];
    return self;
}

// LiveContainer と同じく「最初のシーンの最初のウィンドウ」に載せる
- (void)attach {
    UIWindowScene *scene = nil;
    for (UIScene *s in UIApplication.sharedApplication.connectedScenes)
        if ([s isKindOfClass:UIWindowScene.class] && s.activationState == UISceneActivationStateForegroundActive) { scene = (UIWindowScene *)s; break; }
    UIWindow *window = _window ?: scene.windows.firstObject;
    UIView *root = window.rootViewController.view;
    if (!root.subviews.count) return; // 本体 UI の準備前に MultitaskDockManager を触ると落ちる
    if (!_home && !window.isKeyWindow) return;
    _window = window;
    UIView *host = [self windowHost];
    [self hideOfficialDock];
    [self hookMaximizedSize];
    LCHSHookScene();
    [self hookTermination];
    if (!_home) {
        _home = [[LCHSHomeView alloc] initWithFrame:window.bounds];
        _home.autoresizingMask = UIViewAutoresizingNone;
        _curtain = [UIView new];
        _curtain.backgroundColor = UIColor.blackColor;
        _curtain.hidden = YES;
        __weak typeof(self) me = self;
        _home.onClose = ^{ [me showLiveContainer]; };
        _home.onLaunch = ^{ [me launched]; };
        _home.focusRunning = ^BOOL(NSString *folder) { return [me focusFolder:folder]; };
        [self makeBar];
        [self makeToggle];
        [self setHomeVisible:_homeWanted];
    }
    // ホームはアプリ窓(windowHostingView)のすぐ下 = デスクトップの位置
    if (host.superview) {
        NSArray *subs = host.superview.subviews;
        NSUInteger h = [subs indexOfObject:host];
        NSUInteger hi = [subs indexOfObject:_home];
        if (_home.superview != host.superview || hi == NSNotFound || hi > h)
            [host.superview insertSubview:_home atIndex:h];
        // 順序は ホーム → 黒幕 → アプリ窓
        if (_curtain.superview == host.superview &&
            [host.superview.subviews indexOfObject:_curtain] < [host.superview.subviews indexOfObject:_home])
            [host.superview insertSubview:_curtain aboveSubview:_home];
    } else if (_home.superview != window) {
        [window addSubview:_home];
    }
    [self layoutBar];
}

- (void)makeBar {
    _pill = [UIView new];
    _pill.backgroundColor = UIColor.blackColor;
    NSArray *symbols = @[@"arrowtriangle.backward.fill", @"circle.fill", @"square.fill"];
    NSArray *labels = @[L(@"戻る"), L(@"ホーム"), L(@"アプリスイッチャー")];
    SEL actions[] = {@selector(goBack), @selector(goHome), @selector(toggleSwitcher)};
    for (NSInteger i = 0; i < 3; i++) {
        UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
        b.tintColor = [UIColor colorWithWhite:0.85 alpha:1];
        b.accessibilityLabel = labels[i];
        [b setImage:[UIImage systemImageNamed:symbols[i] withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:16]]
           forState:UIControlStateNormal];
        [b addTarget:self action:actions[i] forControlEvents:UIControlEventTouchUpInside];
        if (i == 1) // ● の長押し: 手前のアプリの情報 / 設定
            [b addGestureRecognizer:[[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(pillHeld:)]];
        [_pill addSubview:b];
    }
}

// オフセット変更を最大化窓の下端にも伝える(シーン更新を再送させる)
- (void)barOffsetChanged {
    [_insetSent removeAllObjects];
    [self layoutBar];
}

- (void)languageChanged {
    NSArray *labels = @[L(@"戻る"), L(@"ホーム"), L(@"アプリスイッチャー")];
    for (NSInteger i = 0; i < 3 && i < (NSInteger)_pill.subviews.count; i++)
        _pill.subviews[i].accessibilityLabel = labels[i];
    _toggle.accessibilityLabel = L(@"独自ホームに切り替え");
    [self layoutBar];
}

- (void)makeToggle {
    _toggle = [UIButton buttonWithType:UIButtonTypeSystem];
    _toggle.bounds = CGRectMake(0, 0, 40, 40);
    _toggle.backgroundColor = [UIColor colorWithWhite:0.1 alpha:0.7];
    _toggle.layer.cornerRadius = 20;
    _toggle.tintColor = UIColor.whiteColor;
    _toggle.accessibilityLabel = L(@"独自ホームに切り替え");
    [_toggle setImage:[UIImage systemImageNamed:@"square.grid.2x2.fill"] forState:UIControlStateNormal];
    [_toggle addTarget:self action:@selector(openHome) forControlEvents:UIControlEventTouchUpInside];
    [_toggle addGestureRecognizer:[[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(dragToggle:)]];
}
- (void)openHome {
    [self setHomeVisible:YES];
    [self layoutBar];
    [_home animateInFromFirstPage:NO];
}
- (void)dragToggle:(UIPanGestureRecognizer *)g {
    CGPoint p = [g locationInView:_window];
    CGSize s = _window.bounds.size;
    _toggle.center = CGPointMake(MAX(26, MIN(s.width - 26, p.x)), MAX(60, MIN(s.height - 40, p.y)));
    if (g.state == UIGestureRecognizerStateEnded)
        [UD setObject:NSStringFromCGPoint(CGPointMake(_toggle.center.x / s.width, _toggle.center.y / s.height)) forKey:kBtn];
}

- (void)layoutBar {
    if (!_window || !_pill) return;
    CGSize s = _window.bounds.size;
    CGFloat h = LCHSBarHeight(_window);
    CGFloat reserved = LCHSBarReserved(_window);
    // オフセット分だけバーを上下する。上げた時は下の隙間もバーの黒で埋める
    CGRect bar = CGRectMake(0, s.height - reserved, s.width, MAX(h, reserved));
    if (!CGRectEqualToRect(_pill.frame, bar)) {
        _pill.frame = bar;
        CGFloat w = MIN(s.width / 3, 130);
        for (NSInteger i = 0; i < 3; i++)
            _pill.subviews[i].frame = CGRectMake(s.width / 2 + (i - 1.5) * w, h > 42 ? -5 : 0, w, h); // インジケータがある端末では少し上
    }
    UIView *host = _home.superview;
    CGRect area = CGRectMake(0, 0, s.width, s.height - reserved);
    CGRect homeFrame = [host convertRect:area fromView:_window];
    if (host && !CGRectEqualToRect(_home.frame, homeFrame)) _home.frame = homeFrame;

    // 最大化中は、窓の丸い角の後ろを黒で塞ぐ(ホームや LC の画面を透けさせない)
    UIView *front = self.frontApp;
    BOOL maxed = NO;
    for (UIView *w in self.appWindows) {
        BOOL m = NO;
        @try { m = [[[w _viewDelegate] valueForKey:@"isMaximized"] boolValue]; } @catch (NSException *e) {}
        CGFloat radius = m ? 0 : 10;
        if (w.layer.cornerRadius != radius) w.layer.cornerRadius = radius;
        [self insetWindow:w maximized:m];
        if (w == front) maxed = m;
    }
    UIView *winHost = [self windowHost];
    if (winHost.superview) {
        if (_curtain.superview != winHost.superview) [winHost.superview insertSubview:_curtain belowSubview:winHost];
        CGRect full = [winHost.superview convertRect:_window.bounds fromView:_window];
        if (!CGRectEqualToRect(_curtain.frame, full)) _curtain.frame = full;
    }
    _curtain.hidden = !maxed;
    UIView *st = self.settingsPanel;
    [_home setVideoActive:!_home.hidden && !maxed && !_switcher && (!st || st.hidden) &&
        UIApplication.sharedApplication.applicationState == UIApplicationStateActive];

    // バーを隠すのは「LiveContainer 本体の画面」の時だけ。それ以外(独自ホーム/アプリ/
    // スイッチャー/ホーム設定)は、モーダルが出ていても必ず出す。
    // 以前は presentedViewController があるだけで隠していたため、独自ホームや
    // アプリ表示中でもアラート/シート/ピッカーでバーが消えていた。
    BOOL presented = _window.rootViewController.presentedViewController != nil;
    BOOL onLiveContainer = _home.hidden && !front && !_switcher && !(st && !st.hidden);
    _pill.hidden = onLiveContainer;
    _toggle.hidden = !onLiveContainer || presented;
    // オフセット変更を設定/スイッチャーの高さにも即反映する
    if (st) { CGRect f = st.frame; f.size.height = s.height - reserved; st.frame = f; }
    if (_switcher) { CGRect f = _switcher.frame; f.size = CGSizeMake(s.width, s.height - reserved); _switcher.frame = f; }

    CGPoint r = CGPointMake((s.width - 36) / s.width, (s.height - _window.safeAreaInsets.bottom - 110) / s.height);
    NSString *saved = [UD stringForKey:kBtn];
    if (saved) r = CGPointFromString(saved);
    CGPoint c = CGPointMake(MAX(26, MIN(s.width - 26, r.x * s.width)), MAX(60, MIN(s.height - 40, r.y * s.height)));
    UIGestureRecognizerState drag = _toggle.gestureRecognizers.firstObject.state;
    if (drag != UIGestureRecognizerStateBegan && drag != UIGestureRecognizerStateChanged) _toggle.center = c;

    if (_switcher) [_window bringSubviewToFront:_switcher];
    if (_toggle.superview != _window) [_window addSubview:_toggle];
    else if (!_toggle.hidden) [_window bringSubviewToFront:_toggle];
    if (_window.subviews.lastObject != _pill && !_pill.hidden) [_window addSubview:_pill];
}

// 最大化した窓はバーの上で終わらせる(アプリの作りに関係なく、バーに隠れる部分が出ない)。
// 上部バーを隠している時は、窓をステータスバーの下から始める
- (void)hookMaximizedSize {
    if (_sizeHooked) return;
    Method m = class_getInstanceMethod(NSClassFromString(@"DecoratedAppSceneViewController"),
                                       NSSelectorFromString(@"updateMaximizedSafeAreaWithSettings:"));
    if (!m) return;
    _sizeHooked = YES;
    SEL sel = method_getName(m);
    UIEdgeInsets (*orig)(id, SEL, id) = (void *)method_getImplementation(m);
    method_setImplementation(m, imp_implementationWithBlock(^UIEdgeInsets(UIViewController *vc, id settings) {
        UIEdgeInsets r = orig(vc, sel, settings);
        UIWindow *w = vc.view.window;
        if (!w) return r;
        BOOL barHidden = NO;
        CGFloat scale = 1;
        @try {
            barHidden = ((UIView *)[vc valueForKey:@"navigationBar"]).hidden;
            scale = MAX(0.1, [[vc valueForKey:@"scaleRatio"] doubleValue]);
            UIEdgeInsets i = [[settings valueForKey:@"peripheryInsets"] UIEdgeInsetsValue];
            if (barHidden) { r.top = w.safeAreaInsets.top; i.top = 0; }
            BOOL landscape = w.bounds.size.width > w.bounds.size.height;
            r.bottom = landscape ? 0 : LCHSBarReserved(w);
            i.bottom = landscape ? 0 : LCHSAppInset(w) / scale;
            [settings setValue:[NSValue valueWithUIEdgeInsets:i] forKey:@"peripheryInsets"];
            if (w.bounds.size.height > w.bounds.size.width)
                [settings setValue:[NSValue valueWithUIEdgeInsets:i] forKey:@"safeAreaInsetsPortrait"];
        } @catch (NSException *e) {}
        return r;
    }));
}

// 新しい窓や余白の変更は、一度シーンを更新してアプリへ送らせる
- (void)insetWindow:(UIView *)win maximized:(BOOL)max {
    CGFloat value = max ? LCHSAppInset(_window) : 0;
    if (value != [objc_getAssociatedObject(win, "lchsInset") doubleValue]) [_insetSent removeObject:win];
    if ([_insetSent containsObject:win]) return;
    id scene = nil;
    @try { scene = [[[win _viewDelegate] valueForKey:@"appSceneVC"] valueForKeyPath:@"presenter.scene"]; } @catch (NSException *e) {}
    if (![scene respondsToSelector:@selector(updateSettingsWithBlock:)]) return; // 起動中。次の回で
    [scene updateSettingsWithBlock:^(id settings) {}];
    objc_setAssociatedObject(win, "lchsInset", @(value), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [_insetSent addObject:win];
}

// 手動で終了した時は、本体のページめくりアニメーションを省く
- (void)hookTermination {
    static BOOL done;
    Method m = class_getInstanceMethod(NSClassFromString(@"DecoratedAppSceneViewController"), NSSelectorFromString(@"appSceneVCAppDidExit:"));
    if (done || !m) return;
    done = YES;
    SEL sel = method_getName(m);
    void (*orig)(id, SEL, id) = (void *)method_getImplementation(m);
    method_setImplementation(m, imp_implementationWithBlock(^(UIViewController *vc, id scene) {
        BOOL manual = NO;
        NSString *uuid = nil;
        @try {
            manual = [[vc valueForKey:@"isAppTerminationRequested"] boolValue];
            uuid = [[vc valueForKey:@"dataUUID"] description];
        } @catch (NSException *e) {}
        Class dock = NSClassFromString(@"MultitaskDockManager") ?: NSClassFromString(@"LiveContainerSwiftUI.MultitaskDockManager");
        if (!manual || !uuid || ![dock respondsToSelector:@selector(shared)]) { orig(vc, sel, scene); return; }
        [[dock shared] removeRunningApp:uuid];
        [vc.view removeFromSuperview];
        [vc removeFromParentViewController]; // 閉じた窓のコントローラを残さない
    }));
}

- (void)terminate:(UIView *)win {
    if (!win || [_closing containsObject:win]) return;
    if ([win isKindOfClass:LCHSSettings.class]) {
        [_shots removeObjectForKey:kSettingsID];
        [win removeFromSuperview];
        return;
    }
    NSString *k = [self keyOf:win];
    if (k) [_shots removeObjectForKey:k];
    [_closing addObject:win];
    id vc = [win _viewDelegate];
    win.hidden = YES; // プロセスの終了を待たずに画面から消す
    [vc closeWindow];
}

- (UIView *)settingsPanel {
    for (UIView *v in _window.subviews) if ([v isKindOfClass:LCHSSettings.class]) return v;
    return nil;
}

- (UIView *)frontApp {
    UIView *front = nil;
    // 最大化/最小化アニメーション中は alpha が下がるので、少しでも見えていれば表示中とみなす
    for (UIView *w in self.appWindows) if (!w.hidden && w.alpha > 0.01) front = w;
    return front;
}

// ホーム設定は閉じずにしまって、スイッチャーから戻れるようにする
- (void)minimizeSettings {
    UIView *st = self.settingsPanel;
    if (!st || st.hidden) return;
    UIView *shot = [st snapshotViewAfterScreenUpdates:NO];
    if (shot) _shots[kSettingsID] = shot;
    st.hidden = YES;
}

// ◀
- (void)goBack {
    if (_switcher) { [self hideSwitcher]; return; }
    if (self.settingsPanel && !self.settingsPanel.hidden) { [(LCHSSettings *)self.settingsPanel close]; return; }
    UIView *front = self.frontApp;
    if (front) {
        NSString *uuid = [self keyOf:front];
        if (!uuid) return;
        // アプリ内で戻れなかったという返事が来たら、最小化してホームへ(Android と同じ)
        if (![_backObserved containsObject:uuid]) {
            int token;
            __weak typeof(self) me = self;
            notify_register_dispatch([@"com.lchs.noback." stringByAppendingString:uuid].UTF8String, &token, dispatch_get_main_queue(), ^(int t) {
                [me captureVisible];
                [[me.frontApp _viewDelegate] minimizeWindow];
            });
            [_backObserved addObject:uuid];
        }
        notify_post([@"com.lchs.back." stringByAppendingString:uuid].UTF8String);
        return;
    }
    if (_home.hidden) { [self setHomeVisible:YES]; return; }
    if (![_home goBack]) [_home goFirstPage];
}

// ● (素早く2回で LiveContainer の画面へ)
- (void)goHome {
    NSTimeInterval now = CACurrentMediaTime();
    BOOL twice = now - _lastHomeTap < 0.4;
    _lastHomeTap = now;
    if (twice) { _lastHomeTap = 0; [self showLiveContainer]; return; }
    BOOL arriving = _home.hidden || self.frontApp || _switcher;
    [self hideSwitcher];
    [self minimizeSettings];
    [self minimizeAll];
    [self setHomeVisible:YES];
    [_home goFirstPage];
    if (arriving) [_home animateInFromFirstPage:YES];
}

// ■
- (void)toggleSwitcher {
    if (_switcher) { [self hideSwitcher]; return; }
    [self minimizeSettings];
    [self showSwitcher];
}

- (void)showLiveContainer {
    [self minimizeSettings];
    [self minimizeAll];
    [self setHomeVisible:NO];
    [self layoutBar];
}

- (void)setHomeVisible:(BOOL)on {
    _homeWanted = on;
    if (on && _home.hidden) [_home reload];
    _home.hidden = !on;
    [self layoutBar];
}

- (void)launched {
    // デスクトップ位置に置けなかった場合はホームを閉じて起動先を見せる
    if (_home.superview == _window) [self setHomeVisible:NO];
}

- (NSArray<UIView *> *)appWindows {
    NSMutableArray *list = [NSMutableArray array];
    for (UIView *v in [self windowHost].subviews) {
        id vc = [v respondsToSelector:@selector(_viewDelegate)] ? [v _viewDelegate] : nil;
        if ([vc isKindOfClass:NSClassFromString(@"DecoratedAppSceneViewController")] && ![_closing containsObject:v]) [list addObject:v];
    }
    return list;
}

// LiveContainer 標準の Dock と、最大化中の窓の上部バーを出さない
- (void)hideOfficialDock {
    Class c = NSClassFromString(@"MultitaskDockManager") ?: NSClassFromString(@"LiveContainerSwiftUI.MultitaskDockManager");
    if (![UD boolForKey:kHideDock] || ![c respondsToSelector:@selector(shared)]) return;
    id m = [c shared];
    Ivar iv = class_getInstanceVariable(c, "hostingController");
    id hc = iv ? object_getIvar(m, iv) : nil;
    if ([hc isKindOfClass:UIViewController.class]) ((UIViewController *)hc).view.hidden = YES;
    if (!hc) {
        UIView *root = _window.rootViewController.view;
        for (UIView *v in _window.subviews) { // ivar が読めない版向け。Dock の中身は AnyView
            NSString *cls = NSStringFromClass(v.class);
            if (v != root && [cls containsString:@"HostingView"] && [cls containsString:@"AnyView"]) v.hidden = YES;
        }
    }
    // LC は「Dock が折りたたまれていて最大化中」の時に上部バーを隠す
    @try {
        if (![[m valueForKey:@"isCollapsed"] boolValue]) {
            [m setValue:@YES forKey:@"isCollapsed"];
            if ([m respondsToSelector:@selector(notifyDockCollapseChanged)]) [m notifyDockCollapseChanged];
        }
    } @catch (NSException *e) {}
}

- (NSString *)keyOf:(UIView *)win {
    if ([win isKindOfClass:LCHSSettings.class]) return kSettingsID;
    @try { return [[[win _viewDelegate] valueForKey:@"dataUUID"] description]; } @catch (NSException *e) { return nil; }
}
- (NSString *)folderOf:(UIView *)win {
    @try { return [[win _viewDelegate] valueForKeyPath:@"appSceneVC.bundleId"]; } @catch (NSException *e) { return nil; }
}
- (void)captureVisible {
    for (UIView *w in self.appWindows) {
        if (w.hidden || w.alpha < 0.9) continue;
        UIView *shot = [w snapshotViewAfterScreenUpdates:NO];
        NSString *k = [self keyOf:w];
        if (shot && k) _shots[k] = shot;
    }
}

- (void)minimizeAll {
    [self captureVisible];
    for (UIView *v in self.appWindows) [[v _viewDelegate] minimizeWindow];
}

- (BOOL)focusFolder:(NSString *)folder {
    for (UIView *w in self.appWindows)
        if ([[self folderOf:w] isEqualToString:folder]) { [self focus:w]; return YES; }
    return NO;
}

// ボタン長押し: 手前のアプリの情報
- (void)pillHeld:(UILongPressGestureRecognizer *)g {
    if (g.state != UIGestureRecognizerStateBegan) return;
    UIView *front = nil;
    for (UIView *w in self.appWindows) if (!w.hidden) front = w;
    for (LCHSApp *a in LCHSScanApps())
        if (front && [a.folder isEqualToString:[self folderOf:front]]) { LCHSShowInfo(a, _window); return; }
    [_home openSettingsFrom:_pill];
}

#pragma mark Switcher

- (void)hideSwitcher {
    UIView *old = _switcher;
    old.userInteractionEnabled = NO;
    [UIView animateWithDuration:0.2 animations:^{
        old.alpha = 0;
        old.transform = CGAffineTransformMakeScale(1.08, 1.08);
    } completion:^(BOOL f) { [old removeFromSuperview]; }];
    _switcher = nil;
    _cardScroll = nil;
    [self layoutBar];
}

- (UIVisualEffect *)glass {
    Class g = NSClassFromString(@"UIGlassEffect"); // iOS 26 以降の Liquid Glass
    return g ? [g new] : [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThinMaterialDark];
}

- (void)showSwitcher {
    [self captureVisible];
    [self hideSwitcher];
    [_window endEditing:YES];
    UIVisualEffectView *v = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterial]];
    CGRect area = _window.bounds;
    area.size.height -= LCHSBarReserved(_window);
    v.frame = area;
    v.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    CGFloat W = v.bounds.size.width, H = v.bounds.size.height;
    UIEdgeInsets in = _window.safeAreaInsets;
    in.bottom = 0;

    UIButton *bg = [UIButton buttonWithType:UIButtonTypeCustom];
    bg.frame = v.bounds;
    bg.accessibilityLabel = L(@"閉じる");
    bg.backgroundColor = [UIColor colorWithWhite:0 alpha:0.15];
    [bg addTarget:self action:@selector(hideSwitcher) forControlEvents:UIControlEventTouchUpInside];
    [v.contentView addSubview:bg];

    _cardWins = [self.appWindows reverseObjectEnumerator].allObjects; // 手前が先頭
    if (self.settingsPanel) _cardWins = [@[self.settingsPanel] arrayByAddingObjectsFromArray:_cardWins];
    _cardApps = LCHSScanApps();
    _cards = [NSMutableArray array];
    // カードは画面と同じ縦横比
    CGFloat ch = H - in.top - 64, cw = ch * W / H;
    if (cw > W * 0.68) { cw = W * 0.68; ch = cw * H / W; }
    _cardStep = cw * 0.8; // 隣と少し重ねる
    CGFloat cy = in.top + 52 + (H - in.top - 64 - ch) / 2;

    _headIcon = [[UIImageView alloc] initWithFrame:CGRectMake(0, cy - 40, 30, 30)];
    _headIcon.layer.cornerRadius = 7;
    _headIcon.clipsToBounds = YES;
    _headName = [[UILabel alloc] initWithFrame:CGRectMake(0, cy - 40, 0, 30)];
    _headName.textColor = UIColor.whiteColor;
    _headName.font = [UIFont systemFontOfSize:19 weight:UIFontWeightSemibold];
    [v.contentView addSubview:_headIcon];
    [v.contentView addSubview:_headName];

    UIScrollView *s = [[UIScrollView alloc] initWithFrame:CGRectMake(0, cy, W, ch)];
    s.showsHorizontalScrollIndicator = NO;
    s.decelerationRate = UIScrollViewDecelerationRateFast;
    s.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    s.clipsToBounds = NO;
    s.delegate = self;
    [v.contentView addSubview:s];
    [s addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(switcherTap:)]];
    _cardScroll = s;

    for (NSInteger i = 0; i < (NSInteger)_cardWins.count; i++) {
        UIView *win = _cardWins[i];
        LCHSApp *app = [self appOf:win];
        UIView *card = [[UIView alloc] initWithFrame:CGRectMake((W - cw) / 2 + i * _cardStep, 0, cw, ch)];
        card.backgroundColor = [UIColor colorWithWhite:0.08 alpha:1];
        card.layer.cornerRadius = 28;
        card.layer.cornerCurve = kCACornerCurveContinuous;
        card.clipsToBounds = YES;
        card.layer.borderWidth = 1;
        card.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.18].CGColor;
        card.tag = i;
        card.isAccessibilityElement = YES;
        card.accessibilityLabel = app.name ?: [[win _viewDelegate] title];
        UIImageView *icon = [[UIImageView alloc] initWithImage:app.icon ?: [UIImage systemImageNamed:@"app.fill"]];
        icon.frame = CGRectMake((cw - 80) / 2, (ch - 80) / 2, 80, 80);
        icon.layer.cornerRadius = 18;
        icon.clipsToBounds = YES;
        [card addSubview:icon];
        UIView *shot = _shots[[self keyOf:win] ?: @""];
        if (shot && shot.bounds.size.width > 0) {
            shot.transform = CGAffineTransformIdentity;
            CGFloat k = MAX(cw / shot.bounds.size.width, ch / shot.bounds.size.height);
            shot.center = CGPointMake(cw / 2, ch / 2);
            shot.transform = CGAffineTransformMakeScale(k, k);
            shot.userInteractionEnabled = NO;
            [card addSubview:shot];
        }
        UISwipeGestureRecognizer *up = [[UISwipeGestureRecognizer alloc] initWithTarget:self action:@selector(swipeClose:)];
        up.direction = UISwipeGestureRecognizerDirectionUp;
        [card addGestureRecognizer:up];
        [card addGestureRecognizer:[[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(cardHeld:)]];
        [s addSubview:card];
        [_cards addObject:card];
    }
    s.contentSize = CGSizeMake(W + MAX(0, (NSInteger)_cards.count - 1) * _cardStep, ch);

    if (!_cardWins.count) {
        _headName.text = L(@"起動中のアプリはありません");
        [_headName sizeToFit];
        _headName.center = CGPointMake(W / 2, H / 2);
        _headIcon.hidden = YES;
    }

    _switcher = v;
    [_window addSubview:v];
    [self updateCards];
    v.alpha = 0;
    [UIView animateWithDuration:0.22 animations:^{ v.alpha = 1; }];
    // カードは右から順に滑り込む
    for (NSInteger i = 0; i < (NSInteger)_cards.count; i++) {
        UIView *card = _cards[i];
        CGAffineTransform rest = card.transform;
        card.transform = CGAffineTransformConcat(CGAffineTransformMakeScale(0.82, 0.82), CGAffineTransformMakeTranslation(W * 0.45 + i * 30, 0));
        [UIView animateWithDuration:0.45 delay:MIN(i, 4) * 0.04 usingSpringWithDamping:0.82 initialSpringVelocity:0
                            options:UIViewAnimationOptionAllowUserInteraction animations:^{ card.transform = rest; } completion:nil];
    }
}

- (LCHSApp *)appOf:(UIView *)win {
    if ([win isKindOfClass:LCHSSettings.class]) {
        LCHSApp *a = [LCHSApp new];
        a.folder = kSettingsID;
        a.name = L(@"ホーム設定");
        return a;
    }
    NSString *f = [self folderOf:win];
    for (LCHSApp *a in _cardApps) if ([a.folder isEqualToString:f]) return a;
    return nil;
}

// 中央のカードを大きくし、そのアプリ名を上に出す
- (void)updateCards {
    if (!_cardScroll || !_cards.count) return;
    CGFloat x = _cardScroll.contentOffset.x, W = _cardScroll.bounds.size.width;
    for (NSInteger i = 0; i < (NSInteger)_cards.count; i++) {
        CGFloat d = MIN(1, fabs(i * _cardStep - x) / _cardStep);
        _cards[i].transform = CGAffineTransformMakeScale(1 - d * 0.1, 1 - d * 0.1);
    }
    // 中央に近いカードほど手前にする(タップやスワイプもそのカードが受ける)
    for (UIView *card in [_cards sortedArrayUsingComparator:^NSComparisonResult(UIView *a, UIView *b) {
            CGFloat da = fabs(a.tag * self->_cardStep - x), db = fabs(b.tag * self->_cardStep - x);
            return da > db ? NSOrderedAscending : da < db ? NSOrderedDescending : NSOrderedSame;
        }]) [_cardScroll bringSubviewToFront:card];
    NSInteger c = MAX(0, MIN((NSInteger)_cards.count - 1, lround(x / _cardStep)));
    LCHSApp *app = [self appOf:_cardWins[c]];
    _headIcon.image = app.icon;
    _headName.text = app.name ?: [[_cardWins[c] _viewDelegate] title];
    [_headName sizeToFit];
    CGFloat nw = MIN(_headName.bounds.size.width, W - 90), total = nw + 40, y = _headIcon.center.y;
    _headIcon.center = CGPointMake((W - total) / 2 + 15, y);
    _headName.frame = CGRectMake((W - total) / 2 + 40, y - 15, nw, 30);
}
- (void)scrollViewDidScroll:(UIScrollView *)s { [self updateCards]; }
- (void)scrollViewWillEndDragging:(UIScrollView *)s withVelocity:(CGPoint)v targetContentOffset:(inout CGPoint *)t {
    NSInteger i = lround(t->x / _cardStep);
    t->x = MAX(0, MIN((NSInteger)_cards.count - 1, i)) * _cardStep;
}

- (NSInteger)cardAt:(CGPoint)p {
    for (UIView *v in _cardScroll.subviews.reverseObjectEnumerator)
        if ([_cards containsObject:v] && CGRectContainsPoint(v.frame, p)) return v.tag;
    return NSNotFound;
}
- (void)switcherTap:(UITapGestureRecognizer *)g {
    NSInteger i = [self cardAt:[g locationInView:_cardScroll]];
    if (i == NSNotFound) { [self hideSwitcher]; return; }
    UIView *win = _cardWins[i];
    [self zoomCard:_cards[i]];
    [self focus:win];
    [self setMaximized:YES window:win];
}
// 選んだカードがそのまま画面へ広がる
- (void)zoomCard:(UIView *)card {
    UIView *shot = [card snapshotViewAfterScreenUpdates:NO];
    if (!shot) return;
    shot.frame = [card.superview convertRect:card.frame toView:_window];
    shot.userInteractionEnabled = NO;
    shot.layer.cornerRadius = 28;
    shot.clipsToBounds = YES;
    CGRect full = _window.bounds;
    full.size.height -= LCHSBarReserved(_window);
    dispatch_async(dispatch_get_main_queue(), ^{ // スイッチャーを閉じた後に一番手前へ
        [self->_window addSubview:shot];
        [UIView animateWithDuration:0.3 delay:0 options:UIViewAnimationOptionCurveEaseInOut animations:^{
            shot.frame = full;
            shot.layer.cornerRadius = 0;
        } completion:^(BOOL f) {
            [UIView animateWithDuration:0.18 animations:^{ shot.alpha = 0; } completion:^(BOOL g) { [shot removeFromSuperview]; }];
        }];
    });
}
// 長押し: ウィンドウモードにする
- (void)cardHeld:(UILongPressGestureRecognizer *)g {
    if (g.state != UIGestureRecognizerStateBegan) return;
    UIView *win = _cardWins[g.view.tag];
    [self focus:win];
    [self setMaximized:NO window:win];
}
- (void)setMaximized:(BOOL)max window:(UIView *)win {
    id vc = [win _viewDelegate];
    @try {
        if ([[vc valueForKey:@"isMaximized"] boolValue] != max) [vc maximizeWindow];
    } @catch (NSException *e) {}
}

- (void)focus:(UIView *)win {
    [self hideSwitcher];
    if (!win) return;
    if ([win isKindOfClass:LCHSSettings.class]) {
        win.hidden = NO;
        [win.superview bringSubviewToFront:win];
        return;
    }
    [self minimizeSettings]; // 設定がアプリの上に残らないように
    [[win _viewDelegate] unminimizeWindowPiP];
    [win.superview bringSubviewToFront:win];
    [self layoutBar];
}

- (void)swipeClose:(UISwipeGestureRecognizer *)g {
    UIView *card = g.view;
    NSInteger i = [_cards indexOfObject:card];
    if (i == NSNotFound) return;
    UIView *win = _cardWins[i];
    [_cards removeObjectAtIndex:i];
    NSMutableArray *wins = [_cardWins mutableCopy];
    [wins removeObjectAtIndex:i];
    _cardWins = wins;
    for (NSInteger k = 0; k < (NSInteger)_cards.count; k++) _cards[k].tag = k;
    [self terminate:win];
    CGFloat W = _cardScroll.bounds.size.width, cw = card.bounds.size.width;
    // 操作は止めずに、飛ばすのと詰めるのを同時に行う
    [UIView animateWithDuration:0.25 delay:0 options:UIViewAnimationOptionAllowUserInteraction animations:^{
        card.transform = CGAffineTransformMakeTranslation(0, -card.bounds.size.height);
        card.alpha = 0;
        for (NSInteger k = 0; k < (NSInteger)self->_cards.count; k++)
            self->_cards[k].center = CGPointMake((W - cw) / 2 + k * self->_cardStep + cw / 2, self->_cards[k].center.y);
        self->_cardScroll.contentSize = CGSizeMake(W + MAX(0, (NSInteger)self->_cards.count - 1) * self->_cardStep, self->_cardScroll.bounds.size.height);
        [self updateCards];
    } completion:^(BOOL f) { [card removeFromSuperview]; }];
    if (!_cards.count) [self hideSwitcher]; // 最後の一つならそのまま閉じる
}

@end

// 本体が通常起動しようとした時も、マルチタスク起動に差し替える
static BOOL (*gOrigLaunch)(id, SEL, NSUInteger);
static BOOL LCHSLaunchHook(id cls, SEL sel, NSUInteger classic) {
    NSString *folder = [UD stringForKey:@"selected"], *uuid = [UD stringForKey:@"selectedContainer"];
    Class utils = NSClassFromString(@"LCUtils");
    if ([UD boolForKey:kForce] && uuid.length && [folder.pathExtension isEqualToString:@"app"] &&
        [utils respondsToSelector:@selector(launchMultitaskGuestApp:completionHandler:)]) {
        for (LCHSApp *a in LCHSScanApps()) {
            if (![a.folder isEqualToString:folder]) continue;
            if ([a.name.lowercaseString containsString:@"youtube"] || [a.name.lowercaseString containsString:@"twitch"]) break;
            NSDictionary *lc = [NSDictionary dictionaryWithContentsOfFile:[a.path stringByAppendingPathComponent:@"LCAppInfo.plist"]];
            if ([lc[@"isJITNeeded"] boolValue] || [lc[@"is32bit"] boolValue]) break;
            [(id)utils launchMultitaskGuestApp:a.name completionHandler:^(NSNumber *pid, NSError *e) {}];
            return YES;
        }
    }
    return gOrigLaunch(cls, sel, classic);
}

static LCHSController *gController;

#pragma mark - Guest side: ◀ の処理(アプリのプロセス内で動く)

static UIView *LCHSFindWeb(UIView *v) {
    if (v.hidden || v.alpha < 0.1) return nil;
    Class web = NSClassFromString(@"WKWebView");
    if (web && [v isKindOfClass:web] && v.window && [[v valueForKey:@"canGoBack"] boolValue]) return v;
    for (UIView *c in v.subviews.reverseObjectEnumerator) {
        UIView *f = LCHSFindWeb(c);
        if (f) return f;
    }
    return nil;
}

static UINavigationController *LCHSFindNav(UIViewController *c) {
    if ([c isKindOfClass:UITabBarController.class]) return LCHSFindNav(((UITabBarController *)c).selectedViewController);
    for (UIViewController *child in c.childViewControllers.reverseObjectEnumerator) {
        if (child.isViewLoaded && !child.view.window) continue;
        UINavigationController *n = LCHSFindNav(child);
        if (n) return n;
    }
    if ([c isKindOfClass:UINavigationController.class] && ((UINavigationController *)c).viewControllers.count > 1)
        return (UINavigationController *)c;
    return nil;
}

static BOOL LCHSGuestBack(void) {
    UIWindow *win = nil;
    for (UIScene *s in UIApplication.sharedApplication.connectedScenes) {
        if (![s isKindOfClass:UIWindowScene.class]) continue;
        for (UIWindow *w in ((UIWindowScene *)s).windows)
            if (!w.hidden && w.rootViewController && (!win || w.isKeyWindow)) win = w;
    }
    UIViewController *top = win.rootViewController;
    while (top.presentedViewController) top = top.presentedViewController;
    if (!top) return NO;
    if ([top isKindOfClass:UIAlertController.class]) return YES; // 確認ダイアログは勝手に閉じない
    UIView *web = LCHSFindWeb(top.view);
    if (web) { ((void (*)(id, SEL))objc_msgSend)(web, NSSelectorFromString(@"goBack")); return YES; }
    UINavigationController *nav = LCHSFindNav(top);
    if (nav) { [nav popViewControllerAnimated:YES]; return YES; }
    if (top.presentingViewController) { [top dismissViewControllerAnimated:YES completion:nil]; return YES; }
    return NO;
}

static UIWindow *gGuestHomeWindow;
static void LCHSGuestHomeTap(void) {
    [UIApplication.sharedApplication openURL:[NSURL URLWithString:@"livecontainer://livecontainer-launch?bundle-name=ui"] options:@{} completionHandler:nil];
}
static void LCHSGuestStart(void) {
    NSString *bid = [NSString stringWithFormat:@"%@ %@", NSBundle.mainBundle.bundleIdentifier ?: @"", [UD stringForKey:@"selected"] ?: @""].lowercaseString;
    if ([bid containsString:@"youtube"] || [bid containsString:@"twitch"]) {
        for (int i = 1; i <= 10; i++) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(i * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            UIWindowScene *scene = nil;
            for (UIScene *sc in UIApplication.sharedApplication.connectedScenes)
                if ([sc isKindOfClass:UIWindowScene.class]) scene = (UIWindowScene *)sc;
            if (!scene || gGuestHomeWindow) return;
            gGuestHomeWindow = [[UIWindow alloc] initWithWindowScene:scene];
            gGuestHomeWindow.windowLevel = UIWindowLevelAlert + 1;
            gGuestHomeWindow.backgroundColor = UIColor.clearColor;
            UIViewController *vc = [UIViewController new];
            vc.view.backgroundColor = UIColor.clearColor;
            UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
            b.frame = CGRectMake(16, scene.coordinateSpace.bounds.size.height - 110, 52, 52);
            b.backgroundColor = [UIColor colorWithWhite:0.1 alpha:0.65];
            b.layer.cornerRadius = 26;
            b.tintColor = UIColor.whiteColor;
            [b setImage:[UIImage systemImageNamed:@"house.fill"] forState:UIControlStateNormal];
            [b addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { LCHSGuestHomeTap(); }] forControlEvents:UIControlEventTouchUpInside];
            [vc.view addSubview:b];
            gGuestHomeWindow.rootViewController = vc;
            [gGuestHomeWindow makeKeyAndVisible];
        });
    }
    NSString *uuid = NSHomeDirectory().lastPathComponent;
    int token;
    notify_register_dispatch([@"com.lchs.back." stringByAppendingString:uuid].UTF8String, &token, dispatch_get_main_queue(), ^(int t) {
        if (!LCHSGuestBack()) notify_post([@"com.lchs.noback." stringByAppendingString:uuid].UTF8String);
    });
}

// 共有アプリは App Group 側の Tweaks を読むので、自分の写しを置く
static void LCHSMirrorToGroup(void) {
    Class shared = NSClassFromString(@"LCSharedUtils");
    Dl_info info;
    if (![shared respondsToSelector:@selector(appGroupPath)] || !dladdr((const void *)&LCHSMirrorToGroup, &info) || !info.dli_fname) return;
    NSURL *group = [shared appGroupPath];
    if (!group) return;
    NSFileManager *fm = NSFileManager.defaultManager;
    NSString *src = @(info.dli_fname);
    NSString *dir = [group.path stringByAppendingPathComponent:@"LiveContainer/Tweaks"];
    NSString *dst = [dir stringByAppendingPathComponent:@"LCHomeScreen.dylib"];
    if ([src isEqualToString:dst] || [fm contentsEqualAtPath:src andPath:dst]) return;
    [fm createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
    NSString *tmp = [dst stringByAppendingString:@".tmp"];
    [fm removeItemAtPath:tmp error:nil];
    if ([fm copyItemAtPath:src toPath:tmp error:nil]) rename(tmp.fileSystemRepresentation, dst.fileSystemRepresentation);
}

__attribute__((constructor)) static void LCHSInit(void) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        NSDictionary *e = NSProcessInfo.processInfo.environment;
        NSString *msg = [NSString stringWithFormat:@"bid=%@\nselected=%@\nHOME=%@\nLC_HOME=%@\nLP_HOME=%@",
            NSBundle.mainBundle.bundleIdentifier, [UD stringForKey:@"selected"], e[@"HOME"], e[@"LC_HOME_PATH"], e[@"LP_HOME_PATH"]];
        UIWindowScene *scene = nil;
        for (UIScene *sc in UIApplication.sharedApplication.connectedScenes)
            if ([sc isKindOfClass:UIWindowScene.class]) scene = (UIWindowScene *)sc;
        if (!scene) return;
        static UIWindow *dbg;
        dbg = [[UIWindow alloc] initWithWindowScene:scene];
        dbg.windowLevel = UIWindowLevelAlert + 2;
        UIViewController *vc = [UIViewController new];
        dbg.rootViewController = vc;
        [dbg makeKeyAndVisible];
        UIAlertController *a = [UIAlertController alertControllerWithTitle:@"LCHS debug" message:msg preferredStyle:UIAlertControllerStyleAlert];
        [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
        [vc presentViewController:a animated:YES completion:nil];
    });
    dispatch_async(dispatch_get_main_queue(), ^{
        // LiveContainer 本体だけで動かす(ゲスト / LiveProcess では何もしない)
        NSDictionary *env = NSProcessInfo.processInfo.environment;
        NSString *bid = NSBundle.mainBundle.bundleIdentifier.lowercaseString;
        NSString *sel = [[UD stringForKey:@"selected"] ?: @"" lowercaseString];
        if ([sel containsString:@"youtube"] || [sel containsString:@"twitch"]) { LCHSGuestStart(); return; }
        if (env[@"LP_HOME_PATH"] || ![bid containsString:@"livecontainer"] ||
            (env[@"LC_HOME_PATH"] && ![env[@"HOME"] isEqualToString:env[@"LC_HOME_PATH"]])) {
            LCHSGuestStart(); // アプリ側では「戻る」の受け付けだけ
            return;
        }
        LCHSMirrorToGroup();
        if (![UD boolForKey:@"LCHSMultitaskInitialized"]) { // 初回だけ「マルチタスクで開く」を有効化
            [UD setBool:YES forKey:kMultiKey];
            [UD setBool:YES forKey:@"LCHSMultitaskInitialized"];
        }
        [UD registerDefaults:@{kForce: @YES, kHideDock: @YES, kPad: @0, kBarOffset: @0, kLaunchHome: @NO}];
        LCHSHookScene();
        if (![UD boolForKey:@"LCHSMaximizeInitialized"]) {
            [UD setBool:YES forKey:kMaxKey];
            [UD setBool:YES forKey:@"LCHSMaximizeInitialized"];
        }
        Method m = class_getClassMethod(NSClassFromString(@"LCSharedUtils"), NSSelectorFromString(@"launchToGuestAppWithClassicMode:"));
        if (m) gOrigLaunch = (void *)method_setImplementation(m, (IMP)LCHSLaunchHook);
        gController = [LCHSController new];
    });
}
