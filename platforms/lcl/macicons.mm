#import <AppKit/AppKit.h>
#include <cstdlib>
#include <cstring>

// 2026-12-18：由 Finder 使用的系统服务读取图标；返回独立 PNG 数据供 Pascal 缓存。
extern "C" void *ico_mac_icon(const char *target, const char *kind, size_t *length) {
    @autoreleasepool {
        *length = 0;
        NSString *path = [NSString stringWithUTF8String:target];
        NSWorkspace *workspace = [NSWorkspace sharedWorkspace];
        NSImage *icon = nil;
        if (path && [[NSFileManager defaultManager] fileExistsAtPath:path]) {
            icon = [workspace iconForFile:path];
        } else if (std::strcmp(kind, "folder") == 0) {
            icon = [NSImage imageNamed:NSImageNameFolder];
        } else {
            NSString *ext = [path pathExtension];
            icon = [workspace iconForFileType:ext.length ? ext : @"txt"];
        }
        if (!icon) return nullptr;
        NSBitmapImageRep *bitmap = [[NSBitmapImageRep alloc]
            initWithBitmapDataPlanes:nullptr pixelsWide:108 pixelsHigh:108 bitsPerSample:8
            samplesPerPixel:4 hasAlpha:YES isPlanar:NO colorSpaceName:NSDeviceRGBColorSpace
            bytesPerRow:0 bitsPerPixel:0];
        if (!bitmap) return nullptr;
        [NSGraphicsContext saveGraphicsState];
        [NSGraphicsContext setCurrentContext:[NSGraphicsContext graphicsContextWithBitmapImageRep:bitmap]];
        [icon drawInRect:NSMakeRect(0, 0, 108, 108) fromRect:NSZeroRect
               operation:NSCompositingOperationCopy fraction:1.0];
        [NSGraphicsContext restoreGraphicsState];
        NSData *png = [bitmap representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
        if (!png.length) return nullptr;
        void *copy = std::malloc(png.length);
        if (copy) {
            std::memcpy(copy, png.bytes, png.length);
            *length = png.length;
        }
        return copy;
    }
}

// 2026-12-18：在分配图标数据的同一运行库中释放内存。
extern "C" void ico_mac_free(void *data) { std::free(data); }
