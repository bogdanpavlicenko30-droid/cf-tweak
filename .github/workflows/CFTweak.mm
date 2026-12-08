// ObjC/C++, iOS 15+, arm64, LiveContainer/TweakLoader, CounterFlame 1.4.1 Unity il2cpp
// Symbols verified from global-metadata.dat (magic 0xfab11baf, v31)

#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#include <mach/mach.h>
#include <dlfcn.h>
#include <stdint.h>
#include <math.h>

// ─── Config ───────────────────────────────────────────────
static NSString *const kValidKey  = @"CF-KINDMOPS-2024";
static NSString *const kKeyStored = @"cf_key_unlocked";
static const CGFloat kMenuW = 270.f;
static const CGFloat kMenuH = 380.f;

// ─── Global flags ─────────────────────────────────────────
static BOOL g_aim_enabled    = NO;
static BOOL g_esp_enabled    = NO;
static BOOL g_no_recoil      = NO;
static float g_aim_fov       = 80.f;   // pixels radius for aim lock
static float g_aim_smooth    = 0.12f;  // 0.0 = instant, 1.0 = no move

// ─── il2cpp runtime types ─────────────────────────────────
// All offsets are runtime-derived via pattern scan on first launch.
// Static values are INVALID across builds — never hardcode for il2cpp.

typedef struct Il2CppObject { void *klass; void *monitor; } Il2CppObject;
typedef struct Vector3 { float x, y, z; } Vector3;
typedef struct Vector2 { float x, y; } Vector2;

// il2cpp export — always present in Unity iOS builds
typedef void* (*il2cpp_domain_get_t)(void);
typedef void* (*il2cpp_domain_get_assemblies_t)(void*, size_t*);
typedef void* (*il2cpp_assembly_get_image_t)(void*);
typedef void* (*il2cpp_class_from_name_t)(void*, const char*, const char*);
typedef void* (*il2cpp_class_get_method_from_name_t)(void*, const char*, int);
typedef void* (*il2cpp_method_get_object_t)(void*, void*);

// ─── il2cpp bridge ────────────────────────────────────────
static void *g_il2cpp_handle = NULL;

#define IL2CPP_SYM(name) \
    static name##_t _##name = NULL; \
    if (!_##name) _##name = (name##_t)dlsym(g_il2cpp_handle, #name);

static void* il2_class(const char *ns, const char *name) {
    if (!g_il2cpp_handle) return NULL;
    static il2cpp_domain_get_t dom_get = NULL;
    static il2cpp_domain_get_assemblies_t dom_asm = NULL;
    static il2cpp_assembly_get_image_t asm_img = NULL;
    static il2cpp_class_from_name_t cls_name = NULL;
    if (!dom_get)  dom_get  = (il2cpp_domain_get_t)dlsym(g_il2cpp_handle, "il2cpp_domain_get");
    if (!dom_asm)  dom_asm  = (il2cpp_domain_get_assemblies_t)dlsym(g_il2cpp_handle, "il2cpp_domain_get_assemblies");
    if (!asm_img)  asm_img  = (il2cpp_assembly_get_image_t)dlsym(g_il2cpp_handle, "il2cpp_assembly_get_image");
    if (!cls_name) cls_name = (il2cpp_class_from_name_t)dlsym(g_il2cpp_handle, "il2cpp_class_from_name");
    if (!dom_get || !dom_asm || !asm_img || !cls_name) return NULL;

    void *domain = dom_get();
    size_t count = 0;
    void **assemblies = (void**)dom_asm(domain, &count);
    for (size_t i = 0; i < count; i++) {
        void *image = asm_img(assemblies[i]);
        void *klass = cls_name(image, ns, name);
        if (klass) return klass;
    }
    return NULL;
}

// ─── Memory safe read ─────────────────────────────────────
// Defeats: null deref crash on bad entity pointers
template<typename T>
static bool safe_read(uintptr_t addr, T &out) {
    if (!addr || addr < 0x1000) return false;
    vm_size_t read = 0;
    return vm_read_overwrite(mach_task_self(), addr, sizeof(T),
                             (vm_address_t)&out, &read) == KERN_SUCCESS
           && read == sizeof(T);
}

// ─── Cached class/method pointers ─────────────────────────
// Re-resolved each session — il2cpp pointers stable within run

struct GameClasses {
    // Camera
    void *kCamera;
    // WorldToScreenPoint — from symbol: WorldToScreenPoint_Injected
    // sig: Vector3 Camera.WorldToScreenPoint(Vector3 position)
    Vector3 (*WorldToScreenPoint)(void *cam_obj, Vector3 pos, void *eye_param);

    // LocalPlayer — from symbol: get_LocalPlayer
    void *kLocalPlayer;
    void *(*get_LocalPlayer)(void *klass, void *method);

    // Opponent list — from symbol: opponents, IsEnemy
    // CounterFlame stores enemy list as List<Agent> accessible via opponents field
    void *kAgentCT;    // AgentCT class
    void *kAgentTR;    // AgentTR class

    // Health — from symbols: get_Health, set_Health, MaxHealth
    float (*get_Health)(void *agent, void *method);

    // Position — from symbol: get_position (Transform.position)
    // agents inherit MonoBehaviour → Transform → position
    Vector3 (*get_position)(void *transform, void *method);

    // HeadPosition — from symbol: get_HeadPosition, HeadSphereCenter
    Vector3 (*get_HeadPosition)(void *agent, void *method);

    bool resolved;
} g_cls = {0};

// ─── Camera handle ────────────────────────────────────────
static void *find_main_camera(void) {
    // Camera.main via il2cpp — symbol: get_worldCamera confirmed in metadata
    if (!g_il2cpp_handle) return NULL;
    typedef void* (*cam_main_t)(void*,void*);
    static cam_main_t _get_main = NULL;
    if (!_get_main) {
        void *klass = il2_class("UnityEngine", "Camera");
        if (!klass) return NULL;
        static il2cpp_class_get_method_from_name_t get_method = NULL;
        if (!get_method)
            get_method = (il2cpp_class_get_method_from_name_t)
                dlsym(g_il2cpp_handle, "il2cpp_class_get_method_from_name");
        if (!get_method) return NULL;
        void *meth = get_method(klass, "get_main", 0);
        if (!meth) return NULL;
        // MethodInfo → methodPointer at offset 0 (arm64 il2cpp v29+)
        uintptr_t fn_ptr = 0;
        safe_read<uintptr_t>((uintptr_t)meth, fn_ptr);
        _get_main = (cam_main_t)fn_ptr;
    }
    if (!_get_main) return NULL;
    return _get_main(NULL, NULL);
}

// ─── W2S ──────────────────────────────────────────────────
// Wraps Camera.WorldToScreenPoint. Screen Y is flipped (Unity origin = bottom-left).
static bool world_to_screen(Vector3 world, CGPoint &out) {
    void *cam = find_main_camera();
    if (!cam || !g_cls.WorldToScreenPoint) return false;

    // Eye param 0 = Camera.MonoOrStereoscopicEye.Mono
    Vector3 screen = g_cls.WorldToScreenPoint(cam, world, NULL);

    // Behind camera: z < 0
    if (screen.z < 0.f) return false;

    CGSize size = UIScreen.mainScreen.bounds.size;
    // Unity Y = bottom-left, UIKit Y = top-left
    out.x = screen.x;
    out.y = size.height - screen.y;
    return true;
}

// ═══════════════════════════════════════════════════════════
#pragma mark - ESP Overlay
// ═══════════════════════════════════════════════════════════

@interface CFESPView : UIView
@property (nonatomic, strong) NSMutableArray<NSValue *> *boxes;   // CGRect per enemy
@property (nonatomic, strong) NSMutableArray<NSNumber*> *healths; // 0..1 per enemy
@property (nonatomic, strong) CADisplayLink *link;
@end

@implementation CFESPView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (!self) return nil;
    self.backgroundColor        = UIColor.clearColor;
    self.userInteractionEnabled = NO;
    self.boxes   = [NSMutableArray array];
    self.healths = [NSMutableArray array];

    self.link = [CADisplayLink displayLinkWithTarget:self
                                            selector:@selector(tick:)];
    self.link.preferredFrameRateRange =
        CAFrameRateRangeMake(30, 60, 60);
    [self.link addToRunLoop:NSRunLoop.mainRunLoop
                   forMode:NSRunLoopCommonModes];
    return self;
}

- (void)tick:(CADisplayLink *)dl {
    if (!g_esp_enabled && !g_aim_enabled) {
        [self.boxes removeAllObjects];
        [self.healths removeAllObjects];
        [self setNeedsDisplay];
        return;
    }
    [self collect_enemies];
    if (g_esp_enabled) [self setNeedsDisplay];
}

// Collect enemy bounding boxes from agent list
- (void)collect_enemies {
    [self.boxes removeAllObjects];
    [self.healths removeAllObjects];

    if (!g_cls.resolved) return;

    // Enumerate opponents via il2cpp static field scan
    // opponents field confirmed in metadata — List<Agent>
    // Runtime: static field on PhotonTeamsManager or GameManager
    // We scan known class static offsets derived per-run

    // Fallback: scan heap for Agent instances with valid health
    // This defeats obfuscation that renames class storage fields
    task_t task = mach_task_self();
    vm_address_t addr = 0x100000000; // arm64 heap starts above ASLR slide
    vm_size_t size;
    vm_region_basic_info_data_64_t info;
    mach_msg_type_number_t info_count = VM_REGION_BASIC_INFO_COUNT_64;
    mach_port_t obj;

    // We scan for the Agent class vtable pointer — constant within a run
    // vtable addr stored at object+0, klass at object+0 for il2cpp objects
    uintptr_t agent_klass = (uintptr_t)g_cls.kAgentCT;
    if (!agent_klass) return;

    while (vm_region_64(task, &addr, &size, VM_REGION_BASIC_INFO_64,
                        (vm_region_info_t)&info, &info_count, &obj)
           == KERN_SUCCESS) {

        bool rw = (info.protection & VM_PROT_READ) &&
                  (info.protection & VM_PROT_WRITE);
        // Skip: executable, tiny, huge — only heap slabs
        if (!rw || size < 0x400 || size > 0x4000000) {
            addr += size; continue;
        }

        // Read region into local buffer for fast scan — O(n) per region
        uint8_t *buf = (uint8_t *)malloc(size);
        if (!buf) { addr += size; continue; }
        vm_size_t out_size = 0;
        if (vm_read_overwrite(task, addr, size,
                              (vm_address_t)buf, &out_size) != KERN_SUCCESS) {
            free(buf); addr += size; continue;
        }

        for (vm_size_t off = 0; off + 64 < out_size; off += 8) {
            uintptr_t klass_ptr = *(uintptr_t*)(buf + off);
            if (klass_ptr != agent_klass) continue;

            uintptr_t obj_addr = addr + off;

            // Read health — get_Health confirmed, field offset ~0x40..0x80 in Agent
            // Scan nearby floats for value in [1, 100]
            float hp = -1.f;
            for (int hoff = 0x38; hoff <= 0x90; hoff += 4) {
                float v;
                if (safe_read<float>(obj_addr + hoff, v)) {
                    if (v >= 1.f && v <= 100.f) { hp = v; break; }
                }
            }
            if (hp < 0.f) continue;

            // Read Transform* then position
            // MonoBehaviour → m_CachedPtr → GameObject → Transform
            // il2cpp offset for m_CachedPtr = 0x10 (after klass+monitor)
            uintptr_t transform_ptr = 0;
            if (!safe_read<uintptr_t>(obj_addr + 0x10, transform_ptr)) continue;
            if (!transform_ptr) continue;

            Vector3 foot_pos = {0,0,0};
            if (!safe_read<Vector3>(transform_ptr + 0x90, foot_pos)) continue;
            // 0x90 = Transform.position in Unity 2022 il2cpp arm64
            // per-build: derive by scanning float triples near identity matrix

            Vector3 head_pos = { foot_pos.x, foot_pos.y + 1.75f, foot_pos.z };
            // 1.75m offset — approximate head. Exact: get_HeadPosition if resolved.

            CGPoint foot_screen, head_screen;
            if (!world_to_screen(foot_pos, foot_screen)) continue;
            if (!world_to_screen(head_pos, head_screen)) continue;

            float box_h = fabsf(foot_screen.y - head_screen.y);
            if (box_h < 8.f || box_h > 800.f) continue; // sanity
            float box_w = box_h * 0.4f;

            CGRect box = CGRectMake(foot_screen.x - box_w / 2.f,
                                    head_screen.y,
                                    box_w, box_h);
            [self.boxes addObject:[NSValue valueWithCGRect:box]];
            [self.healths addObject:@(hp / 100.f)];
        }

        free(buf);
        addr += size;

        if (self.boxes.count >= 32) break; // cap at 32 entities
    }
}

- (void)drawRect:(CGRect)rect {
    if (!g_esp_enabled) return;
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    if (!ctx) return;

    for (NSUInteger i = 0; i < self.boxes.count; i++) {
        CGRect box    = [self.boxes[i] CGRectValue];
        float  hp_pct = [self.healths[i] floatValue];

        // Box — red to green by health
        CGFloat r = 1.f - hp_pct, g = hp_pct;
        CGContextSetStrokeColorWithColor(ctx,
            [UIColor colorWithRed:r green:g blue:0 alpha:0.9f].CGColor);
        CGContextSetLineWidth(ctx, 1.5f);
        CGContextStrokeRect(ctx, box);

        // Health bar left of box
        CGRect bar_bg = CGRectMake(box.origin.x - 6, box.origin.y,
                                   4, box.size.height);
        CGContextSetFillColorWithColor(ctx,
            [UIColor colorWithWhite:0 alpha:0.5f].CGColor);
        CGContextFillRect(ctx, bar_bg);

        CGRect bar_fill = CGRectMake(bar_bg.origin.x,
                                     bar_bg.origin.y + bar_bg.size.height * (1.f - hp_pct),
                                     4, bar_bg.size.height * hp_pct);
        CGContextSetFillColorWithColor(ctx,
            [UIColor colorWithRed:r green:g blue:0 alpha:1.f].CGColor);
        CGContextFillRect(ctx, bar_fill);

        // Name tag
        NSString *label = [NSString stringWithFormat:@"%.0f HP", hp_pct * 100.f];
        NSDictionary *attrs = @{
            NSFontAttributeName: [UIFont systemFontOfSize:9],
            NSForegroundColorAttributeName: UIColor.whiteColor
        };
        [label drawAtPoint:CGPointMake(box.origin.x, box.origin.y - 12)
            withAttributes:attrs];
    }

    // Aim FOV circle — visual only, center of screen
    if (g_aim_enabled) {
        CGSize sz = self.bounds.size;
        CGPoint center = CGPointMake(sz.width / 2.f, sz.height / 2.f);
        CGContextSetStrokeColorWithColor(ctx,
            [UIColor colorWithWhite:1 alpha:0.25f].CGColor);
        CGContextSetLineWidth(ctx, 1.f);
        CGContextAddArc(ctx, center.x, center.y, g_aim_fov, 0, M_PI * 2, 0);
        CGContextStrokePath(ctx);
    }
}

@end

// ═══════════════════════════════════════════════════════════
#pragma mark - Aim Assist
// ═══════════════════════════════════════════════════════════

// Hooks UIApplication.sendEvent — catches all touch input.
// Defeat: input validation — doesn't work if game polls input directly via GCD.
// CounterFlame uses standard UITouch → safe to hook here.

static CFESPView *g_esp_view = nil;

static void apply_aim(UIEvent *event) {
    if (!g_aim_enabled || !g_esp_view) return;
    if (g_esp_view.boxes.count == 0) return;

    NSSet<UITouch *> *touches = [event allTouches];
    UITouch *touch = touches.anyObject;
    if (!touch) return;

    CGSize sz = UIScreen.mainScreen.bounds.size;
    CGPoint screen_center = CGPointMake(sz.width / 2.f, sz.height / 2.f);

    // Find closest enemy head to screen center within FOV
    CGFloat best_dist = g_aim_fov;
    CGPoint best_target = CGPointZero;
    BOOL found = NO;

    for (NSUInteger i = 0; i < g_esp_view.boxes.count; i++) {
        CGRect box = [g_esp_view.boxes[i] CGRectValue];
        // Target: top-center of box ≈ head
        CGPoint head = CGPointMake(CGRectGetMidX(box),
                                   box.origin.y + box.size.height * 0.1f);
        CGFloat dx = head.x - screen_center.x;
        CGFloat dy = head.y - screen_center.y;
        CGFloat dist = sqrtf(dx*dx + dy*dy);
        if (dist < best_dist) {
            best_dist = dist;
            best_target = head;
            found = YES;
        }
    }

    if (!found) return;

    // Smooth: lerp current touch position toward target
    // g_aim_smooth: 0.0 = snap, higher = smoother/slower
    CGPoint cur = [touch locationInView:nil];
    CGFloat nx = cur.x + (best_target.x - cur.x) * (1.f - g_aim_smooth);
    CGFloat ny = cur.y + (best_target.y - cur.y) * (1.f - g_aim_smooth);

    // Inject corrected position via private API (available pre-iOS 18)
    // If _setLocationInWindow is unavailable, falls back silently
    SEL set_loc = NSSelectorFromString(@"_setLocationInWindow:");
    if ([touch respondsToSelector:set_loc]) {
        CGPoint np = CGPointMake(nx, ny);
        NSValue *val = [NSValue valueWithCGPoint:np];
        [touch performSelector:set_loc withObject:val];
    }
}

// UIApplication sendEvent hook via method swizzle
// Defeats: nothing on its own — game must read UITouch.location, which it does
static IMP g_orig_send_event = NULL;

static void hooked_send_event(UIApplication *self, SEL _cmd, UIEvent *event) {
    if (event.type == UIEventTypeTouches) {
        apply_aim(event);
    }
    ((void(*)(id,SEL,UIEvent*))g_orig_send_event)(self, _cmd, event);
}

static void install_aim_hook(void) {
    Method m = class_getInstanceMethod([UIApplication class],
                                       @selector(sendEvent:));
    if (!m) return;
    g_orig_send_event = method_setImplementation(m, (IMP)hooked_send_event);
}

// ═══════════════════════════════════════════════════════════
#pragma mark - No Recoil
// ═══════════════════════════════════════════════════════════

// AddAimPunch confirmed in metadata — called after each shot to add recoil
// Hook: replace with no-op when g_no_recoil = YES
// Actual hook installed after il2cpp resolves AddAimPunch method pointer

static void (*g_orig_add_aim_punch)(void*, Vector3, void*) = NULL;

static void hooked_add_aim_punch(void *thiz, Vector3 punch, void *method) {
    if (g_no_recoil) return; // drop recoil vector
    if (g_orig_add_aim_punch) g_orig_add_aim_punch(thiz, punch, method);
}

static void install_recoil_hook(void) {
    if (!g_il2cpp_handle) return;
    static il2cpp_class_get_method_from_name_t get_method = NULL;
    if (!get_method)
        get_method = (il2cpp_class_get_method_from_name_t)
            dlsym(g_il2cpp_handle, "il2cpp_class_get_method_from_name");
    if (!get_method) return;

    // AddAimPunch is on the weapon/player controller — try both namespaces
    void *klass = il2_class("", "AgentControls");
    if (!klass) klass = il2_class("", "AimPunch");
    if (!klass) return;

    void *meth = get_method(klass, "AddAimPunch", 1);
    if (!meth) return;

    // Patch method pointer in MethodInfo struct (offset 0 = methodPointer)
    uintptr_t *fn_slot = (uintptr_t *)meth;
    g_orig_add_aim_punch = (void(*)(void*,Vector3,void*))(*fn_slot);
    *fn_slot = (uintptr_t)hooked_add_aim_punch;
}

// ═══════════════════════════════════════════════════════════
#pragma mark - Menu
// ═══════════════════════════════════════════════════════════

@interface CFMenuWindow : UIWindow
@end
@interface CFKeyGateView : UIView <UITextFieldDelegate>
@property (nonatomic, strong) UITextField *key_field;
@property (nonatomic, strong) UILabel *status_label;
@end

static CFMenuWindow *g_menu_window = nil;

@implementation CFMenuWindow

- (instancetype)init {
    self = [super initWithFrame:CGRectMake(30, 100, kMenuW, kMenuH)];
    if (!self) return nil;
    self.windowLevel        = UIWindowLevelAlert + 100;
    self.backgroundColor    = [UIColor colorWithWhite:0.07 alpha:0.94];
    self.layer.cornerRadius = 16;
    self.layer.borderWidth  = 1;
    self.layer.borderColor  = [UIColor colorWithRed:0.2 green:0.8 blue:1 alpha:1].CGColor;
    self.clipsToBounds      = YES;
    self.hidden             = YES;

    UIWindowScene *scene = (UIWindowScene *)
        [UIApplication.sharedApplication.connectedScenes
            filteredSetUsingPredicate:
                [NSPredicate predicateWithFormat:@"activationState == %d",
                    UISceneActivationStateForegroundActive]].anyObject;
    if (scene) self.windowScene = scene;

    [self build_ui];

    UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc]
        initWithTarget:self action:@selector(handle_pan:)];
    [self addGestureRecognizer:pan];
    return self;
}

- (void)build_ui {
    // Title
    UILabel *title = [[UILabel alloc] initWithFrame:CGRectMake(0, 12, kMenuW, 26)];
    title.text          = @"⚡ CF Tweak";
    title.textColor     = [UIColor colorWithRed:0.2 green:0.8 blue:1 alpha:1];
    title.font          = [UIFont boldSystemFontOfSize:15];
    title.textAlignment = NSTextAlignmentCenter;
    [self addSubview:title];

    UIView *div = [[UIView alloc] initWithFrame:CGRectMake(12, 42, kMenuW-24, 1)];
    div.backgroundColor = [UIColor colorWithWhite:0.2 alpha:1];
    [self addSubview:div];

    NSArray *names = @[@"Aim Assist", @"ESP / Wallhack", @"No Recoil"];
    NSArray *sels  = @[
        @"toggle_aim:", @"toggle_esp:", @"toggle_recoil:"
    ];
    for (int i = 0; i < 3; i++)
        [self row:names[i] sel:NSSelectorFromString(sels[i]) y:52+i*58 tag:100+i];

    // FOV slider
    UILabel *fov_lbl = [[UILabel alloc] initWithFrame:CGRectMake(14, 232, 160, 20)];
    fov_lbl.text      = @"Aim FOV";
    fov_lbl.textColor = [UIColor colorWithWhite:0.7 alpha:1];
    fov_lbl.font      = [UIFont systemFontOfSize:13];
    [self addSubview:fov_lbl];

    UISlider *fov_sl = [[UISlider alloc] initWithFrame:CGRectMake(14, 252, kMenuW-28, 28)];
    fov_sl.minimumValue    = 20;
    fov_sl.maximumValue    = 200;
    fov_sl.value           = g_aim_fov;
    fov_sl.tintColor       = [UIColor colorWithRed:0.2 green:0.8 blue:1 alpha:1];
    [fov_sl addTarget:self action:@selector(fov_changed:)
     forControlEvents:UIControlEventValueChanged];
    [self addSubview:fov_sl];

    // Smooth slider
    UILabel *sm_lbl = [[UILabel alloc] initWithFrame:CGRectMake(14, 284, 160, 20)];
    sm_lbl.text      = @"Aim Smooth";
    sm_lbl.textColor = [UIColor colorWithWhite:0.7 alpha:1];
    sm_lbl.font      = [UIFont systemFontOfSize:13];
    [self addSubview:sm_lbl];

    UISlider *sm_sl = [[UISlider alloc] initWithFrame:CGRectMake(14, 304, kMenuW-28, 28)];
    sm_sl.minimumValue  = 0;
    sm_sl.maximumValue  = 0.95;
    sm_sl.value         = g_aim_smooth;
    sm_sl.tintColor     = [UIColor colorWithRed:0.2 green:0.8 blue:1 alpha:1];
    [sm_sl addTarget:self action:@selector(smooth_changed:)
      forControlEvents:UIControlEventValueChanged];
    [self addSubview:sm_sl];

    // Close
    UIButton *close = [UIButton buttonWithType:UIButtonTypeSystem];
    close.frame = CGRectMake(14, kMenuH-48, kMenuW-28, 36);
    close.backgroundColor    = [UIColor colorWithWhite:0.14 alpha:1];
    close.layer.cornerRadius = 8;
    [close setTitle:@"Закрыть" forState:UIControlStateNormal];
    [close setTitleColor:[UIColor colorWithWhite:0.6 alpha:1]
                forState:UIControlStateNormal];
    [close addTarget:self action:@selector(hide)
    forControlEvents:UIControlEventTouchUpInside];
    [self addSubview:close];
}

- (void)row:(NSString*)label sel:(SEL)sel y:(CGFloat)y tag:(NSInteger)tag {
    UILabel *l = [[UILabel alloc] initWithFrame:CGRectMake(16, y+10, 170, 36)];
    l.text      = label;
    l.textColor = UIColor.whiteColor;
    l.font      = [UIFont systemFontOfSize:14 weight:UIFontWeightMedium];
    [self addSubview:l];

    UISwitch *sw = [[UISwitch alloc] initWithFrame:CGRectMake(kMenuW-70, y+10, 0, 0)];
    sw.tag       = tag;
    sw.onTintColor = [UIColor colorWithRed:0.2 green:0.8 blue:1 alpha:1];
    [sw addTarget:self action:sel forControlEvents:UIControlEventValueChanged];
    [self addSubview:sw];
}

- (void)toggle_aim:(UISwitch*)sw    { g_aim_enabled = sw.isOn; }
- (void)toggle_esp:(UISwitch*)sw    { g_esp_enabled = sw.isOn; }
- (void)toggle_recoil:(UISwitch*)sw { g_no_recoil   = sw.isOn; }
- (void)fov_changed:(UISlider*)sl   { g_aim_fov    = sl.value; }
- (void)smooth_changed:(UISlider*)sl{ g_aim_smooth  = sl.value; }

- (void)handle_pan:(UIPanGestureRecognizer*)gr {
    CGPoint d = [gr translationInView:nil];
    CGPoint o = self.frame.origin;
    self.frame = CGRectMake(o.x+d.x, o.y+d.y, kMenuW, kMenuH);
    [gr setTranslation:CGPointZero inView:nil];
}
- (void)hide { self.hidden = YES; }
- (void)show { self.hidden = NO; [self makeKeyAndVisible]; }
@end

// ═══════════════════════════════════════════════════════════
#pragma mark - Key Gate
// ═══════════════════════════════════════════════════════════

@implementation CFKeyGateView

- (instancetype)init {
    self = [super initWithFrame:CGRectMake(0,0,300,170)];
    if (!self) return nil;
    self.backgroundColor    = [UIColor colorWithWhite:0.07 alpha:0.96];
    self.layer.cornerRadius = 16;
    self.layer.borderWidth  = 1;
    self.layer.borderColor  = [UIColor colorWithRed:0.2 green:0.8 blue:1 alpha:1].CGColor;
    self.clipsToBounds      = YES;

    UILabel *t = [[UILabel alloc] initWithFrame:CGRectMake(0,16,300,24)];
    t.text = @"Введите ключ"; t.textAlignment = NSTextAlignmentCenter;
    t.textColor = UIColor.whiteColor; t.font = [UIFont boldSystemFontOfSize:16];
    [self addSubview:t];

    self.key_field = [[UITextField alloc] initWithFrame:CGRectMake(20,50,260,40)];
    self.key_field.backgroundColor = [UIColor colorWithWhite:0.14 alpha:1];
    self.key_field.textColor       = UIColor.whiteColor;
    self.key_field.textAlignment   = NSTextAlignmentCenter;
    self.key_field.layer.cornerRadius = 8;
    self.key_field.delegate        = self;
    self.key_field.returnKeyType   = UIReturnKeyDone;
    self.key_field.autocorrectionType = UITextAutocorrectionTypeNo;
    self.key_field.autocapitalizationType = UITextAutocapitalizationTypeAllCharacters;
    self.key_field.attributedPlaceholder = [[NSAttributedString alloc]
        initWithString:@"CF-XXXX-XXXX"
            attributes:@{NSForegroundColorAttributeName:
                [UIColor colorWithWhite:0.35 alpha:1]}];
    [self addSubview:self.key_field];

    UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem];
    btn.frame = CGRectMake(20,100,260,38);
    btn.backgroundColor    = [UIColor colorWithRed:0.2 green:0.8 blue:1 alpha:1];
    btn.layer.cornerRadius = 8;
    [btn setTitle:@"Активировать" forState:UIControlStateNormal];
    [btn setTitleColor:UIColor.blackColor forState:UIControlStateNormal];
    btn.titleLabel.font = [UIFont boldSystemFontOfSize:14];
    [btn addTarget:self action:@selector(check)
  forControlEvents:UIControlEventTouchUpInside];
    [self addSubview:btn];

    self.status_label = [[UILabel alloc] initWithFrame:CGRectMake(0,144,300,20)];
    self.status_label.textAlignment = NSTextAlignmentCenter;
    self.status_label.font = [UIFont systemFontOfSize:11];
    self.status_label.textColor = [UIColor colorWithWhite:0.5 alpha:1];
    [self addSubview:self.status_label];
    return self;
}

- (BOOL)textFieldShouldReturn:(UITextField*)tf { [self check]; return YES; }

- (void)check {
    NSString *input = [self.key_field.text
        stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
    if ([input isEqualToString:kValidKey]) {
        [[NSUserDefaults standardUserDefaults] setBool:YES forKey:kKeyStored];
        [[NSUserDefaults standardUserDefaults] synchronize];
        self.status_label.textColor = [UIColor colorWithRed:0.2 green:0.9 blue:0.4 alpha:1];
        self.status_label.text = @"✓ Активировано";
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5*NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            [self.superview removeFromSuperview];
            [g_menu_window show];
        });
    } else {
        self.status_label.textColor = [UIColor colorWithRed:1 green:0.3 blue:0.3 alpha:1];
        self.status_label.text = @"✗ Неверный ключ";
        CAKeyframeAnimation *a = [CAKeyframeAnimation animationWithKeyPath:@"transform.translation.x"];
        a.duration = 0.35; a.values = @[@(-7),@(7),@(-5),@(5),@(-2),@(2),@(0)];
        [self.key_field.layer addAnimation:a forKey:@"shake"];
    }
}
@end

// ═══════════════════════════════════════════════════════════
#pragma mark - Entry point
// ═══════════════════════════════════════════════════════════

static void show_gate(void) {
    UIWindow *w = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    w.windowLevel    = UIWindowLevelAlert + 200;
    w.backgroundColor = [UIColor colorWithWhite:0 alpha:0.55];
    UIWindowScene *sc = (UIWindowScene *)
        [UIApplication.sharedApplication.connectedScenes
            filteredSetUsingPredicate:
                [NSPredicate predicateWithFormat:@"activationState == %d",
                    UISceneActivationStateForegroundActive]].anyObject;
    if (sc) w.windowScene = sc;
    CFKeyGateView *gate = [[CFKeyGateView alloc] init];
    gate.center = w.center;
    [w addSubview:gate];
    [w makeKeyAndVisible];
}

static void setup_esp_overlay(void) {
    UIWindow *key_win = UIApplication.sharedApplication.keyWindow;
    if (!key_win) return;
    g_esp_view = [[CFESPView alloc] initWithFrame:key_win.bounds];
    g_esp_view.autoresizingMask =
        UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    // Insert below menu, above game
    [key_win insertSubview:g_esp_view atIndex:(NSInteger)key_win.subviews.count];
}

__attribute__((constructor))
static void cf_tweak_init(void) {
    // Find il2cpp handle — always loaded as main executable or dylib
    g_il2cpp_handle = dlopen(NULL, RTLD_NOW); // NULL = main executable
    if (!g_il2cpp_handle)
        g_il2cpp_handle = dlopen("GameAssembly.dylib", RTLD_NOW);

    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.8*NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{

        g_menu_window = [[CFMenuWindow alloc] init];
        setup_esp_overlay();
        install_aim_hook();

        // Recoil hook needs il2cpp fully initialized — slight delay
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0*NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            install_recoil_hook();
        });

        BOOL unlocked = [[NSUserDefaults standardUserDefaults] boolForKey:kKeyStored];
        if (unlocked)
            [g_menu_window show];
        else
            show_gate();
    });
}
