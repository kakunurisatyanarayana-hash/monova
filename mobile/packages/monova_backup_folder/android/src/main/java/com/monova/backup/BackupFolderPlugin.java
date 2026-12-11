package com.monova.backup;

import android.app.Activity;
import android.content.Context;
import android.content.Intent;
import android.net.Uri;
import android.os.Handler;
import android.os.Looper;
import android.provider.DocumentsContract;
import java.io.OutputStream;
import java.util.Locale;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.embedding.engine.plugins.activity.ActivityAware;
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;
import io.flutter.plugin.common.PluginRegistry;

/** The writer uses applicationContext, so WorkManager needs no open Activity. */
public final class BackupFolderPlugin implements FlutterPlugin, ActivityAware,
        MethodChannel.MethodCallHandler, PluginRegistry.ActivityResultListener {
    private static final int REQUEST = 7041;
    private Context context;
    private ActivityPluginBinding activity;
    private MethodChannel channel;
    private MethodChannel.Result pending;
    private ExecutorService executor;
    private final Handler main = new Handler(Looper.getMainLooper());

    @Override public void onAttachedToEngine(FlutterPluginBinding binding) {
        context = binding.getApplicationContext();
        executor = Executors.newSingleThreadExecutor();
        channel = new MethodChannel(binding.getBinaryMessenger(), "monova/backup_folder");
        channel.setMethodCallHandler(this);
    }
    @Override public void onDetachedFromEngine(FlutterPluginBinding binding) {
        channel.setMethodCallHandler(null);
        executor.shutdown();
        cancelPicker();
    }
    @Override public void onMethodCall(MethodCall call, MethodChannel.Result result) {
        if (call.method.equals("choose")) {
            if (activity == null) { result.error("activity", "Open backup settings to choose a folder.", null); return; }
            if (pending != null) { result.error("busy", "A folder picker is already open.", null); return; }
            pending = result;
            try {
                Intent intent = new Intent(Intent.ACTION_OPEN_DOCUMENT_TREE);
                intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION | Intent.FLAG_GRANT_WRITE_URI_PERMISSION |
                        Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION | Intent.FLAG_GRANT_PREFIX_URI_PERMISSION);
                activity.getActivity().startActivityForResult(intent, REQUEST);
            } catch (Exception e) {
                pending = null;
                result.error("folder_unavailable", "Could not open a shared folder picker.", null);
            }
        } else if (call.method.equals("save")) {
            final String directory = call.argument("directory");
            final String name = call.argument("fileName");
            final byte[] bytes = call.argument("data");
            executor.execute(() -> {
                Uri created = null;
                try {
                    if (directory == null || name == null || bytes == null || !name.endsWith(".monova") ||
                            name.contains("/") || name.contains("\\")) throw new IllegalArgumentException();
                    Uri tree = Uri.parse(directory);
                    requireSharedFolder(tree);
                    Uri parent = DocumentsContract.buildDocumentUriUsingTree(tree, DocumentsContract.getTreeDocumentId(tree));
                    created = DocumentsContract.createDocument(context.getContentResolver(), parent, "application/octet-stream", name);
                    if (created == null) throw new IllegalStateException();
                    try (OutputStream stream = context.getContentResolver().openOutputStream(created, "w")) {
                        if (stream == null) throw new IllegalStateException();
                        stream.write(bytes);
                        stream.flush();
                    }
                    final String saved = created.toString();
                    main.post(() -> result.success(saved));
                } catch (Exception e) {
                    if (created != null) {
                        try { DocumentsContract.deleteDocument(context.getContentResolver(), created); } catch (Exception ignored) { }
                    }
                    main.post(() -> result.error("folder_write", "Backup could not be saved. Re-select the shared folder in backup settings.", null));
                }
            });
        } else { result.notImplemented(); }
    }
    private static void requireSharedFolder(Uri uri) {
        if (!DocumentsContract.isTreeUri(uri)) throw new IllegalArgumentException();
        String id = DocumentsContract.getTreeDocumentId(uri).replace('\\', '/').toLowerCase(Locale.ROOT);
        String path = id.contains(":") ? id.substring(id.indexOf(':') + 1) : id;
        if (path.equals("android/data") || path.startsWith("android/data/") ||
                path.equals("android/obb") || path.startsWith("android/obb/"))
            throw new IllegalArgumentException("Choose Documents or another shared folder.");
    }
    @Override public boolean onActivityResult(int request, int code, Intent data) {
        if (request != REQUEST || pending == null) return false;
        MethodChannel.Result result = pending;
        pending = null;
        if (code != Activity.RESULT_OK || data == null || data.getData() == null) { result.success(null); return true; }
        try {
            Uri uri = data.getData();
            requireSharedFolder(uri);
            int flags = data.getFlags() & (Intent.FLAG_GRANT_READ_URI_PERMISSION | Intent.FLAG_GRANT_WRITE_URI_PERMISSION);
            if ((flags & Intent.FLAG_GRANT_WRITE_URI_PERMISSION) == 0) throw new SecurityException();
            context.getContentResolver().takePersistableUriPermission(uri, flags);
            result.success(uri.toString());
        } catch (Exception e) { result.error("folder_permission", "Choose a writable shared folder, such as Documents/MONOVA Backups.", null); }
        return true;
    }
    private void cancelPicker() {
        if (pending != null) { pending.success(null); pending = null; }
    }
    @Override public void onAttachedToActivity(ActivityPluginBinding binding) {
        activity = binding; binding.addActivityResultListener(this);
    }
    @Override public void onDetachedFromActivityForConfigChanges() {
        if (activity != null) activity.removeActivityResultListener(this);
        activity = null;
    }
    @Override public void onReattachedToActivityForConfigChanges(ActivityPluginBinding binding) { onAttachedToActivity(binding); }
    @Override public void onDetachedFromActivity() { onDetachedFromActivityForConfigChanges(); cancelPicker(); }
}
