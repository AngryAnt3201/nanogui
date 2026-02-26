#include <nanogui/nanogui.h>
#import <Cocoa/Cocoa.h>

NAMESPACE_BEGIN(nanogui)

std::string file_dialog(const std::vector<std::pair<std::string, std::string>> &filetypes, bool save) {
    @autoreleasepool {
        std::string path = "";

        /*
         * On macOS 15+ (Sequoia), both [NSSavePanel runModal] and
         * [NSSavePanel beginWithCompletionHandler:] silently fail when
         * called from inside a GLFW event callback — runModal returns
         * NSModalResponseCancel instantly, and beginWithCompletionHandler
         * never invokes the completion block.
         *
         * The root cause is a conflict between GLFW's event loop and the
         * nested/cooperative modal run loops that NSSavePanel/NSOpenPanel
         * require on macOS 15+.
         *
         * Workaround: shell out to osascript to show the native file
         * dialog in a separate process, bypassing the run loop conflict.
         */
        NSMutableString *typeList = [NSMutableString string];
        for (size_t idx = 0; idx < filetypes.size(); ++idx) {
            if (idx > 0) [typeList appendString:@", "];
            [typeList appendFormat:@"\"%s\"",  filetypes[idx].first.c_str()];
        }

        NSString *script;
        if (save) {
            /* For save, we just get a path - can't easily filter by type in osascript save */
            script = @"POSIX path of (choose file name with prompt \"Save mesh\")";
        } else {
            script = [NSString stringWithFormat:
                @"set theFile to choose file of type {%@} with prompt \"Open mesh\"\n"
                 "POSIX path of theFile", typeList];
        }

        NSTask *task = [[NSTask alloc] init];
        [task setLaunchPath:@"/usr/bin/osascript"];
        [task setArguments:@[@"-e", script]];

        NSPipe *outPipe = [NSPipe pipe];
        [task setStandardOutput:outPipe];
        [task setStandardError:[NSPipe pipe]];

        [task launch];
        [task waitUntilExit];

        if ([task terminationStatus] == 0) {
            NSData *data = [[outPipe fileHandleForReading] readDataToEndOfFile];
            NSString *result = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
            /* Trim trailing newline */
            result = [result stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
            if ([result length] > 0)
                path = [result UTF8String];
        }

        return path;
    }
}

void chdir_to_bundle_parent() {
    NSString *path = [[[NSBundle mainBundle] bundlePath] stringByDeletingLastPathComponent];
    chdir([path fileSystemRepresentation]);
}

NAMESPACE_END(nanogui)
