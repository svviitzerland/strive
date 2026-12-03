// JSON messaging with HuaSideload on the iPhone (a trimmed-down Huawei Wear Engine client).
// Messages look like {"t": type, ...}; on the phone WatchFeature.handle(_:from:) receives them.
//
// This copy adds diagnostics to upstream's version: start()'s report gets a compact status string
// describing which API was picked and whether the identity handshake worked, and send()'s callback
// gets the failure detail. On a GT 6 Pro (API 23) a send can fail while the bridge still looks
// "ready", and the generic message gave no way to tell why.
//
// Important:
//  - '@system.wearengine' does not exist in the OpenHarmony compiler; importing it crashes the app
//    at launch. So it is loaded at runtime with requireModule, falling back to FeatureAbility.
//  - Starting the connection on the app's first page right at launch freezes the watch: show a plain
//    splash page first (pages/index), then call start() on the real page.
//  - Keep each message under ~1 KB.
var PHONE_PACKAGE = '__STRIVE_PHONE_PACKAGE__';   // build-watch-app.sh replaces this with the iPhone app's bundle ID
var PHONE_FINGERPRINT = 'CA612C488CBB19EE1601EAFFFE084ED6AC674AF264A861D9101CF1A3A191693E';   // WatchAppBridge.phoneFingerprint
var STEP_DELAY = 50;

var wearengine = null;
var api = null;
var ready = false;
var starting = false;
var listener = null;
var queue = [];

// Diagnostics, readable from the UI with status().
var diag = {
    module: '?',      // we | none
    version: -1,      // Wear Engine version tail, -1 = unknown
    identity: '?',    // ok | fail | skipped
    api: '?',         // we | fa | none
    subscribe: '?',   // ok | fail
    lastSend: '-'     // ok | fail(...) | -
};

function noop() {}

function describe() {
    return 'mod=' + diag.module + ' v=' + diag.version + ' id=' + diag.identity +
           ' api=' + diag.api + ' sub=' + diag.subscribe + ' tx=' + diag.lastSend;
}

// The watch clips long <text> without wrapping, so the UI reads these two short lines
// instead of describe(): keys are one letter and the whole line stays under ~20 characters.
function line1() {
    return 'm=' + diag.module + ' v=' + diag.version + ' i=' + diag.identity;
}

function line2() {
    return 'a=' + diag.api + ' s=' + diag.subscribe + ' t=' + diag.lastSend;
}

function receive(data) {
    if (!data || data.isRegister || data.isFileType || !listener) {
        return;
    }
    var message;
    try {
        message = JSON.parse(typeof data === 'string' ? data : data.message);
    } catch (e) {
        return;
    }
    if (message && message.t) {
        listener(message);
    }
}

function later(fn) {
    setTimeout(fn, STEP_DELAY);
}

function reason(err) {
    if (err === null || err === undefined) {
        return 'fail';
    }
    if (typeof err === 'object') {
        // Different firmwares use different field names; show whatever is there.
        if (err.code !== undefined) { return 'fail:' + err.code; }
        if (err.errorCode !== undefined) { return 'fail:' + err.errorCode; }
        if (err.errorMessage) { return 'fail:' + err.errorMessage; }
        return 'fail:obj';
    }
    return 'fail:' + String(err);
}

function deliver(item) {
    try {
        api.sendMsg({
            deviceId: 'remote',
            bundleName: PHONE_PACKAGE,
            abilityName: '',
            message: JSON.stringify(item.message),
            success: function () {
                diag.lastSend = 'ok';
                if (item.done) {
                    item.done(true);
                }
            },
            fail: function (err) {
                diag.lastSend = reason(err);
                if (item.done) {
                    item.done(false, diag.lastSend);
                }
            }
        });
    } catch (e) {
        diag.lastSend = 'throw';
        if (item.done) {
            item.done(false, 'throw');
        }
    }
}

// Short pauses between the steps: the screen is drawn first, and if the watch hangs in a call you
// can see which one.
function start(report) {
    report = report || noop;
    if (ready || starting) {
        return;
    }
    starting = true;
    later(function () {
        try {
            wearengine = requireModule('@system.wearengine');
            diag.module = wearengine ? 'we' : 'none';
        } catch (e) {
            wearengine = null;
            diag.module = 'none';
        }
        var version = 0;
        if (wearengine && wearengine.getWearEngineVersion) {
            try {
                wearengine.getWearEngineVersion({
                    sdkVersion: '3',
                    complete: function (text) {
                        var parts = String(text || '').split('.');
                        version = parseInt(parts[parts.length - 1], 10) || 0;
                        diag.version = version;
                    }
                });
            } catch (e) {
                diag.version = -1;
            }
        }
        later(function () {
            if (wearengine && wearengine.setPackageName) {
                try {
                    wearengine.setPackageName({ appName: PHONE_PACKAGE, complete: noop, fail: noop });
                    wearengine.setFingerprint({ appName: PHONE_PACKAGE, appCert: PHONE_FINGERPRINT, complete: noop, fail: noop });
                    diag.identity = 'ok';
                } catch (e) {
                    diag.identity = 'fail';
                }
            } else {
                // No way to tell the watch which phone app to trust; sendMsg is likely to be refused.
                diag.identity = 'skipped';
            }
            later(function () {
                if (version >= 401 && wearengine) {
                    api = wearengine;
                    diag.api = 'we';
                } else if (typeof FeatureAbility !== 'undefined') {
                    api = FeatureAbility;
                    diag.api = 'fa';
                } else if (wearengine) {
                    api = wearengine;
                    diag.api = 'we';
                } else {
                    api = null;
                    diag.api = 'none';
                }
                if (!api) {
                    starting = false;
                    report(describe());
                    return;
                }
                try {
                    api.subscribeMsg({ success: receive, fail: noop });
                    diag.subscribe = 'ok';
                } catch (e) {
                    diag.subscribe = 'fail';
                    starting = false;
                    report(describe());
                    return;
                }
                ready = true;
                starting = false;
                var pending = queue;
                queue = [];
                for (var i = 0; i < pending.length; i++) {
                    deliver(pending[i]);
                }
                report('');
            });
        });
    });
}

export default {
    start: start,
    status: describe,
    line1: line1,
    line2: line2,
    // The raw diagnostics object, so the UI can lay the values out itself.
    diag: function () {
        return diag;
    },
    isReady: function () {
        return ready;
    },
    listen: function (fn) {
        listener = fn;
    },
    send: function (message, done) {
        if (ready) {
            deliver({ message: message, done: done });
        } else {
            // Upstream queues silently; tell the caller instead, so the UI can say "not connected"
            // rather than sit on "loading" forever.
            if (done) {
                done(false, 'not-ready');
            }
        }
    }
};
