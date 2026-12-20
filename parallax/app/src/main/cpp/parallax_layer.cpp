#include <jni.h>

#include <algorithm>
#include <atomic>
#include <chrono>
#include <cmath>
#include <cstdint>
#include <cstring>
#include <dlfcn.h>
#include <mutex>
#include <thread>
#include <vector>

namespace {

struct Il2CppDomain;
struct Il2CppAssembly;
struct Il2CppImage;
struct Il2CppClass;
struct FieldInfo;
struct MethodInfo;
struct Il2CppObject { void* klass; void* monitor; };
struct Il2CppArray;
struct Il2CppThread;

using fn_domain_get = Il2CppDomain* (*)();
using fn_domain_get_assemblies = const Il2CppAssembly** (*)(const Il2CppDomain* domain, size_t* size);
using fn_assembly_get_image = const Il2CppImage* (*)(const Il2CppAssembly* assembly);
using fn_image_get_name = const char* (*)(const Il2CppImage* image);
using fn_class_from_name = Il2CppClass* (*)(const Il2CppImage* image, const char* namespaze, const char* name);
using fn_class_get_field_from_name = FieldInfo* (*)(Il2CppClass* klass, const char* name);
using fn_field_get_offset = size_t (*)(FieldInfo* field);
using fn_field_static_get_value = void (*)(FieldInfo* field, void* value);
using fn_class_get_method_from_name = const MethodInfo* (*)(Il2CppClass* klass, const char* name, int args_count);
using fn_runtime_invoke = Il2CppObject* (*)(const MethodInfo* method, void* obj, void** params, Il2CppObject** exc);
using fn_thread_attach = Il2CppThread* (*)(Il2CppDomain* domain);
using fn_thread_detach = void (*)(Il2CppThread* thread);
using fn_object_unbox = void* (*)(Il2CppObject* obj);

struct Il2CppApi {
    void* handle = nullptr;
    fn_domain_get domain_get = nullptr;
    fn_domain_get_assemblies domain_get_assemblies = nullptr;
    fn_assembly_get_image assembly_get_image = nullptr;
    fn_image_get_name image_get_name = nullptr;
    fn_class_from_name class_from_name = nullptr;
    fn_class_get_field_from_name class_get_field_from_name = nullptr;
    fn_field_get_offset field_get_offset = nullptr;
    fn_field_static_get_value field_static_get_value = nullptr;
    fn_class_get_method_from_name class_get_method_from_name = nullptr;
    fn_runtime_invoke runtime_invoke = nullptr;
    fn_thread_attach thread_attach = nullptr;
    fn_thread_detach thread_detach = nullptr;
    fn_object_unbox object_unbox = nullptr;
    bool ready = false;
};

// Единый строковый конфиг имён IL2CPP (заполнить после дампа).
struct LayerConfig {
    const char* target_image_name;          // например "Assembly-CSharp.dll"
    const char* core_image_name;            // "UnityEngine.CoreModule.dll"
    const char* camera_namespace;           // "UnityEngine"
    const char* camera_class_name;          // "Camera"
    const char* camera_main_method;         // "get_main"
    const char* world_to_cam_method;        // "get_worldToCameraMatrix"
    const char* proj_matrix_method;         // "get_projectionMatrix"
    const char* entity_namespace;           // "<PLACEHOLDER_NS>"
    const char* entity_class_name;          // "<PLACEHOLDER_CLASS>"
    const char* entity_list_field;          // "<PLACEHOLDER_LIST_FIELD>"
    const char* entity_bounds_center_field; // "<PLACEHOLDER_CENTER_FIELD>"
    const char* entity_bounds_extents_field;// "<PLACEHOLDER_EXTENTS_FIELD>"
    float max_distance_meters;
    float min_box_dp;
};

constexpr LayerConfig kLayerConfig{
    "<PLACEHOLDER_ASSEMBLY_DLL>",
    "UnityEngine.CoreModule.dll",
    "UnityEngine",
    "Camera",
    "get_main",
    "get_worldToCameraMatrix",
    "get_projectionMatrix",
    "<PLACEHOLDER_NAMESPACE>",
    "<PLACEHOLDER_CLASS_NAME>",
    "<PLACEHOLDER_LIST_FIELD>",
    "<PLACEHOLDER_CENTER_FIELD>",
    "<PLACEHOLDER_EXTENTS_FIELD>",
    35.0f,
    10.0f
};

struct Vec3 {
    float x = 0.0f;
    float y = 0.0f;
    float z = 0.0f;
};

struct Vec4 {
    float x = 0.0f;
    float y = 0.0f;
    float z = 0.0f;
    float w = 0.0f;
};

struct Mat4 {
    float m[16] = {
        1, 0, 0, 0,
        0, 1, 0, 0,
        0, 0, 1, 0,
        0, 0, 0, 1
    };
};

struct BoundsSample {
    int32_t id = 0;
    float left = 0.0f;
    float top = 0.0f;
    float right = 0.0f;
    float bottom = 0.0f;
    float distance = 0.0f;
};

struct ManagedArrayHeader {
    Il2CppObject obj;
    void* bounds;
    uintptr_t max_length;
    void* vector[1];
};

struct ManagedListHeader {
    Il2CppObject obj;
    ManagedArrayHeader* items;
    int32_t size;
    int32_t version;
};

Il2CppApi g_api;
std::mutex g_buffer_mutex;
std::vector<BoundsSample> g_front_buffer;
std::atomic<bool> g_engine_ready{false};
std::atomic<bool> g_worker_running{false};
std::atomic<int> g_surface_width{0};
std::atomic<int> g_surface_height{0};
std::atomic<float> g_density{1.0f};
std::thread g_worker_thread;

Mat4 mul_mat4(const Mat4& a, const Mat4& b) {
    Mat4 out{};
    for (int col = 0; col < 4; ++col) {
        for (int row = 0; row < 4; ++row) {
            out.m[col * 4 + row] =
                a.m[0 * 4 + row] * b.m[col * 4 + 0] +
                a.m[1 * 4 + row] * b.m[col * 4 + 1] +
                a.m[2 * 4 + row] * b.m[col * 4 + 2] +
                a.m[3 * 4 + row] * b.m[col * 4 + 3];
        }
    }
    return out;
}

Vec4 mul_mat4_vec3(const Mat4& m, const Vec3& v) {
    Vec4 r{};
    r.x = m.m[0] * v.x + m.m[4] * v.y + m.m[8] * v.z + m.m[12];
    r.y = m.m[1] * v.x + m.m[5] * v.y + m.m[9] * v.z + m.m[13];
    r.z = m.m[2] * v.x + m.m[6] * v.y + m.m[10] * v.z + m.m[14];
    r.w = m.m[3] * v.x + m.m[7] * v.y + m.m[11] * v.z + m.m[15];
    return r;
}

bool init_il2cpp_api() {
    if (g_api.ready) {
        return true;
    }
    void* handle = dlopen("libil2cpp.so", RTLD_NOLOAD | RTLD_LAZY);
    if (!handle) {
        handle = dlopen("libil2cpp.so", RTLD_LAZY);
    }
    if (!handle) {
        return false;
    }

    auto sym = [handle](const char* name) -> void* {
        return dlsym(handle, name);
    };

    g_api.handle = handle;
    g_api.domain_get = reinterpret_cast<fn_domain_get>(sym("il2cpp_domain_get"));
    g_api.domain_get_assemblies = reinterpret_cast<fn_domain_get_assemblies>(sym("il2cpp_domain_get_assemblies"));
    g_api.assembly_get_image = reinterpret_cast<fn_assembly_get_image>(sym("il2cpp_assembly_get_image"));
    g_api.image_get_name = reinterpret_cast<fn_image_get_name>(sym("il2cpp_image_get_name"));
    g_api.class_from_name = reinterpret_cast<fn_class_from_name>(sym("il2cpp_class_from_name"));
    g_api.class_get_field_from_name = reinterpret_cast<fn_class_get_field_from_name>(sym("il2cpp_class_get_field_from_name"));
    g_api.field_get_offset = reinterpret_cast<fn_field_get_offset>(sym("il2cpp_field_get_offset"));
    g_api.field_static_get_value = reinterpret_cast<fn_field_static_get_value>(sym("il2cpp_field_static_get_value"));
    g_api.class_get_method_from_name = reinterpret_cast<fn_class_get_method_from_name>(sym("il2cpp_class_get_method_from_name"));
    g_api.runtime_invoke = reinterpret_cast<fn_runtime_invoke>(sym("il2cpp_runtime_invoke"));
    g_api.thread_attach = reinterpret_cast<fn_thread_attach>(sym("il2cpp_thread_attach"));
    g_api.thread_detach = reinterpret_cast<fn_thread_detach>(sym("il2cpp_thread_detach"));
    g_api.object_unbox = reinterpret_cast<fn_object_unbox>(sym("il2cpp_object_unbox"));

    g_api.ready =
        g_api.domain_get && g_api.domain_get_assemblies && g_api.assembly_get_image &&
        g_api.image_get_name && g_api.class_from_name && g_api.class_get_field_from_name &&
        g_api.field_get_offset && g_api.field_static_get_value && g_api.class_get_method_from_name &&
        g_api.runtime_invoke && g_api.thread_attach && g_api.thread_detach && g_api.object_unbox;

    return g_api.ready;
}

const Il2CppImage* find_image(const Il2CppDomain* domain, const char* name) {
    if (!domain || !name || name[0] == '\0' || std::strstr(name, "<PLACEHOLDER_") != nullptr) {
        return nullptr;
    }
    size_t count = 0;
    const Il2CppAssembly** assemblies = g_api.domain_get_assemblies(domain, &count);
    if (!assemblies) {
        return nullptr;
    }
    for (size_t i = 0; i < count; ++i) {
        const Il2CppImage* img = g_api.assembly_get_image(assemblies[i]);
        if (!img) {
            continue;
        }
        const char* img_name = g_api.image_get_name(img);
        if (img_name && std::strcmp(img_name, name) == 0) {
            return img;
        }
    }
    return nullptr;
}

bool read_matrix_via_invoke(void* obj, const MethodInfo* method, Mat4& out_mat) {
    if (!obj || !method) {
        return false;
    }
    Il2CppObject* exc = nullptr;
    Il2CppObject* ret = g_api.runtime_invoke(method, obj, nullptr, &exc);
    if (exc || !ret) {
        return false;
    }
    void* boxed = g_api.object_unbox(ret);
    if (!boxed) {
        return false;
    }
    std::memcpy(&out_mat, boxed, sizeof(Mat4));
    return true;
}

void collect_frame_samples(std::vector<BoundsSample>& out_samples) {
    out_samples.clear();

    const int width = g_surface_width.load(std::memory_order_relaxed);
    const int height = g_surface_height.load(std::memory_order_relaxed);
    const float density = g_density.load(std::memory_order_relaxed);
    if (width <= 0 || height <= 0) {
        g_engine_ready.store(false, std::memory_order_release);
        return;
    }

    if (!init_il2cpp_api()) {
        g_engine_ready.store(false, std::memory_order_release);
        return;
    }

    Il2CppDomain* domain = g_api.domain_get();
    if (!domain) {
        g_engine_ready.store(false, std::memory_order_release);
        return;
    }

    Il2CppThread* attached = g_api.thread_attach(domain);
    if (!attached) {
        g_engine_ready.store(false, std::memory_order_release);
        return;
    }

    const Il2CppImage* core_img = find_image(domain, kLayerConfig.core_image_name);
    const Il2CppImage* target_img = find_image(domain, kLayerConfig.target_image_name);
    if (!core_img || !target_img) {
        g_api.thread_detach(attached);
        g_engine_ready.store(false, std::memory_order_release);
        return;
    }

    Il2CppClass* cam_class = g_api.class_from_name(core_img, kLayerConfig.camera_namespace, kLayerConfig.camera_class_name);
    if (!cam_class) {
        g_api.thread_detach(attached);
        g_engine_ready.store(false, std::memory_order_release);
        return;
    }

    const MethodInfo* get_main = g_api.class_get_method_from_name(cam_class, kLayerConfig.camera_main_method, 0);
    const MethodInfo* get_w2c = g_api.class_get_method_from_name(cam_class, kLayerConfig.world_to_cam_method, 0);
    const MethodInfo* get_proj = g_api.class_get_method_from_name(cam_class, kLayerConfig.proj_matrix_method, 0);
    if (!get_main || !get_w2c || !get_proj) {
        g_api.thread_detach(attached);
        g_engine_ready.store(false, std::memory_order_release);
        return;
    }

    Il2CppObject* cam_exc = nullptr;
    Il2CppObject* main_cam = g_api.runtime_invoke(get_main, nullptr, nullptr, &cam_exc);
    if (cam_exc || !main_cam) {
        g_api.thread_detach(attached);
        g_engine_ready.store(false, std::memory_order_release);
        return;
    }

    Mat4 world_to_cam{};
    Mat4 proj{};
    if (!read_matrix_via_invoke(main_cam, get_w2c, world_to_cam) ||
        !read_matrix_via_invoke(main_cam, get_proj, proj)) {
        g_api.thread_detach(attached);
        g_engine_ready.store(false, std::memory_order_release);
        return;
    }

    const Mat4 view_proj = mul_mat4(proj, world_to_cam);

    Il2CppClass* entity_class = g_api.class_from_name(
        target_img,
        kLayerConfig.entity_namespace,
        kLayerConfig.entity_class_name
    );
    if (!entity_class) {
        g_api.thread_detach(attached);
        g_engine_ready.store(false, std::memory_order_release);
        return;
    }

    FieldInfo* list_field = g_api.class_get_field_from_name(entity_class, kLayerConfig.entity_list_field);
    FieldInfo* center_field = g_api.class_get_field_from_name(entity_class, kLayerConfig.entity_bounds_center_field);
    FieldInfo* extents_field = g_api.class_get_field_from_name(entity_class, kLayerConfig.entity_bounds_extents_field);
    if (!list_field || !center_field || !extents_field) {
        g_api.thread_detach(attached);
        g_engine_ready.store(false, std::memory_order_release);
        return;
    }

    ManagedListHeader* list_obj = nullptr;
    g_api.field_static_get_value(list_field, &list_obj);
    if (!list_obj || !list_obj->items || list_obj->size <= 0) {
        g_api.thread_detach(attached);
        g_engine_ready.store(true, std::memory_order_release);
        return;
    }

    const size_t center_offset = g_api.field_get_offset(center_field);
    const size_t extents_offset = g_api.field_get_offset(extents_field);

    const float fw = static_cast<float>(width);
    const float fh = static_cast<float>(height);
    const float min_size_px = kLayerConfig.min_box_dp * density;

    const int32_t count = list_obj->size;
    for (int32_t i = 0; i < count; ++i) {
        uintptr_t entry_ptr = reinterpret_cast<uintptr_t>(list_obj->items->vector[i]);
        if (entry_ptr == 0) {
            continue;
        }

        Vec3 center{};
        Vec3 extents{};
        std::memcpy(&center, reinterpret_cast<const void*>(entry_ptr + center_offset), sizeof(Vec3));
        std::memcpy(&extents, reinterpret_cast<const void*>(entry_ptr + extents_offset), sizeof(Vec3));

        const float dist = std::sqrt(
            view_proj.m[2] * center.x + view_proj.m[6] * center.y + view_proj.m[10] * center.z + view_proj.m[14]
        );
        const float world_dist = std::sqrt(center.x * center.x + center.y * center.y + center.z * center.z);
        (void)dist;
        if (world_dist > kLayerConfig.max_distance_meters) {
            continue;
        }

        float min_x = fw;
        float min_y = fh;
        float max_x = 0.0f;
        float max_y = 0.0f;
        bool any_in_front = false;

        for (int corner = 0; corner < 8; ++corner) {
            Vec3 p{
                center.x + ((corner & 1) ? extents.x : -extents.x),
                center.y + ((corner & 2) ? extents.y : -extents.y),
                center.z + ((corner & 4) ? extents.z : -extents.z)
            };

            Vec4 clip = mul_mat4_vec3(view_proj, p);
            if (clip.w <= 0.0001f) {
                continue;
            }
            any_in_front = true;

            float inv_w = 1.0f / clip.w;
            float ndc_x = clip.x * inv_w;
            float ndc_y = clip.y * inv_w;

            float sx = (ndc_x * 0.5f + 0.5f) * fw;
            float sy = (-ndc_y * 0.5f + 0.5f) * fh;

            min_x = std::min(min_x, sx);
            min_y = std::min(min_y, sy);
            max_x = std::max(max_x, sx);
            max_y = std::max(max_y, sy);
        }

        if (!any_in_front) {
            continue;
        }

        if (max_x - min_x < min_size_px) {
            float mid_x = 0.5f * (min_x + max_x);
            min_x = mid_x - 0.5f * min_size_px;
            max_x = mid_x + 0.5f * min_size_px;
        }
        if (max_y - min_y < min_size_px) {
            float mid_y = 0.5f * (min_y + max_y);
            min_y = mid_y - 0.5f * min_size_px;
            max_y = mid_y + 0.5f * min_size_px;
        }

        if (max_x < 0.0f || min_x > fw || max_y < 0.0f || min_y > fh) {
            continue;
        }

        out_samples.push_back(BoundsSample{
            i,
            min_x,
            min_y,
            max_x,
            max_y,
            world_dist
        });
    }

    g_api.thread_detach(attached);
    g_engine_ready.store(true, std::memory_order_release);
}

void worker_loop() {
    std::vector<BoundsSample> back_buffer;
    while (g_worker_running.load(std::memory_order_acquire)) {
        auto start = std::chrono::steady_clock::now();
        collect_frame_samples(back_buffer);
        {
            std::lock_guard<std::mutex> lock(g_buffer_mutex);
            g_front_buffer.swap(back_buffer);
        }
        auto elapsed = std::chrono::steady_clock::now() - start;
        constexpr auto step = std::chrono::milliseconds(16);
        if (elapsed < step) {
            std::this_thread::sleep_for(step - elapsed);
        }
    }
}

} // namespace

extern "C" JNIEXPORT jint JNICALL JNI_OnLoad(JavaVM* vm, void* /* reserved */) {
    JNIEnv* env = nullptr;
    if (!vm || vm->GetEnv(reinterpret_cast<void**>(&env), JNI_VERSION_1_6) != JNI_OK) {
        return JNI_ERR;
    }

    bool expected = false;
    if (g_worker_running.compare_exchange_strong(expected, true)) {
        g_worker_thread = std::thread(worker_loop);
    }
    return JNI_VERSION_1_6;
}

extern "C" JNIEXPORT void JNICALL
Java_com_parallax_layer_LayerBridge_nativeSetViewport(
    JNIEnv* /* env */,
    jclass /* clazz */,
    jint width,
    jint height,
    jfloat density
) {
    g_surface_width.store(width, std::memory_order_relaxed);
    g_surface_height.store(height, std::memory_order_relaxed);
    if (density > 0.0f) {
        g_density.store(density, std::memory_order_relaxed);
    }
}

extern "C" JNIEXPORT jboolean JNICALL
Java_com_parallax_layer_LayerBridge_nativeIsReady(
    JNIEnv* /* env */,
    jclass /* clazz */
) {
    return g_engine_ready.load(std::memory_order_acquire) ? JNI_TRUE : JNI_FALSE;
}

extern "C" JNIEXPORT jint JNICALL
Java_com_parallax_layer_LayerBridge_nativeCopyBounds(
    JNIEnv* env,
    jclass /* clazz */,
    jintArray out_ids,
    jfloatArray out_rects,
    jfloatArray out_distances,
    jint max_items
) {
    if (!out_ids || !out_rects || !out_distances || max_items <= 0) {
        return 0;
    }

    std::vector<BoundsSample> snapshot;
    {
        std::lock_guard<std::mutex> lock(g_buffer_mutex);
        snapshot = g_front_buffer;
    }

    const int count = std::min<int>(static_cast<int>(snapshot.size()), max_items);
    if (count <= 0) {
        return 0;
    }

    std::vector<jint> ids(count);
    std::vector<jfloat> rects(count * 4);
    std::vector<jfloat> distances(count);

    for (int i = 0; i < count; ++i) {
        const BoundsSample& s = snapshot[i];
        ids[i] = s.id;
        rects[i * 4 + 0] = s.left;
        rects[i * 4 + 1] = s.top;
        rects[i * 4 + 2] = s.right;
        rects[i * 4 + 3] = s.bottom;
        distances[i] = s.distance;
    }

    env->SetIntArrayRegion(out_ids, 0, count, ids.data());
    env->SetFloatArrayRegion(out_rects, 0, count * 4, rects.data());
    env->SetFloatArrayRegion(out_distances, 0, count, distances.data());
    return count;
}
