// Spotify on the watch: a scrollable track list you can actually pick from, which the watch's
// built-in music control cannot do (it only offers next/previous).
//
// The watch has no network. Every request goes to HuaSideload on the iPhone, which talks to the
// Spotify Web API and plays on the phone through Spotify Connect:
//
//   watch  {t:'ls',o:N}  list page   phone  {t:'ls',o:N,a:[titles],b:[artists],m:1}
//   watch  {t:'pl',i:N}  play item   phone  {t:'np',s:title,b:artist,p:1}
//   watch  {t:'pp'|'nx'|'pv'|'np'}   phone  {t:'er',s:reason}
//
// Titles and artists arrive already cut to length: the lite runtime does not wrap <text> and
// silently clips or pushes out anything taller than its box, which is what made long titles
// disappear when title and artist shared one line.
//
// Written for the watch's lite JS engine (JerryScript): plain `var` and `function`, no arrow
// functions, no classes, no template strings.
//
// The eight rows are bound one by one (r0..r7 with handlers s0..s7) instead of a `for` loop with
// $idx: passing the index through onclick is the kind of thing this runtime quietly drops, and a
// list whose taps do nothing would be hard to tell from a broken bridge.

// The rotating crown cannot drive this app: the lite compiler rejects the event outright with
// "tag `list` not support event `rotation`" — that event belongs to ArkUI Full. The crown may
// still scroll <list> at the system level, which needs no code here.

import bridge from '../../common/bridge.js';

var PAGE = 8;
var PLAY_ICON = '/common/images/play.png';
var PAUSE_ICON = '/common/images/pause.png';
var ROW_BG = '#1A1A1D';
var ROW_FG = '#FFFFFF';
var ON_BG = '#123B22';
var ON_FG = '#1DB954';
var BTN_BG = '#1F1F22';
var BTN_ON = '#1DB954';
var REPEAT_ICON = '/common/images/repeat.png';
var REPEAT_ONE_ICON = '/common/images/repeat-one.png';
var HEART_ICON = '/common/images/heart.png';
var HEART_ON_ICON = '/common/images/heart-on.png';

export default {
    data: {
        now: 'Memuat…',
        nowArtist: '',
        playIcon: PLAY_ICON,
        repeatIcon: REPEAT_ICON,
        repeatBg: BTN_BG,
        likeIcon: HEART_ICON,
        likeBg: BTN_BG,
        r0: '', r1: '', r2: '', r3: '', r4: '', r5: '', r6: '', r7: '',
        a0: '', a1: '', a2: '', a3: '', a4: '', a5: '', a6: '', a7: '',
        v0: false, v1: false, v2: false, v3: false, v4: false, v5: false, v6: false, v7: false,
        bg0: ROW_BG, bg1: ROW_BG, bg2: ROW_BG, bg3: ROW_BG,
        bg4: ROW_BG, bg5: ROW_BG, bg6: ROW_BG, bg7: ROW_BG,
        fg0: ROW_FG, fg1: ROW_FG, fg2: ROW_FG, fg3: ROW_FG,
        fg4: ROW_FG, fg5: ROW_FG, fg6: ROW_FG, fg7: ROW_FG,
        playing: -1,
        hasPrev: false,
        hasNext: false,
        offset: 0
    },

    onInit() {
        var that = this;

        bridge.listen(function (message) {
            if (message.t === 'ls') {
                that.showList(message);
            } else if (message.t === 'np') {
                that.now = message.s || '-';
                that.nowArtist = message.b || '';
                that.playIcon = message.p ? PAUSE_ICON : PLAY_ICON;
                // r: 0 off, 1 whole context, 2 this track. The icon shows which of the two
                // repeat kinds is on; the green background shows that it is on at all.
                that.repeatIcon = message.r === 2 ? REPEAT_ONE_ICON : REPEAT_ICON;
                that.repeatBg = message.r ? BTN_ON : BTN_BG;
                that.likeIcon = message.l ? HEART_ON_ICON : HEART_ICON;
                that.likeBg = message.l ? BTN_ON : BTN_BG;
            } else if (message.t === 'er') {
                that.now = message.s || 'Gagal';
                that.nowArtist = '';
            }
        });

        // Never start the bridge on the app's very first page: pages/index is a plain splash that
        // router.replace()s here, so by now it is safe.
        bridge.start(function (problem) {
            if (problem) {
                that.now = 'Jembatan gagal';
                that.nowArtist = problem;
                return;
            }
            that.ask({ t: 'np' });
            that.ask({ t: 'ls', o: 0 });
        });
    },

    onDestroy() {
        bridge.listen(null);
    },

    // Highlights one row (or none, with -1). The colours go through bound inline styles because
    // this runtime rejects data binding on `class`.
    mark(index) {
        this.playing = index;
        this.bg0 = index === 0 ? ON_BG : ROW_BG; this.fg0 = index === 0 ? ON_FG : ROW_FG;
        this.bg1 = index === 1 ? ON_BG : ROW_BG; this.fg1 = index === 1 ? ON_FG : ROW_FG;
        this.bg2 = index === 2 ? ON_BG : ROW_BG; this.fg2 = index === 2 ? ON_FG : ROW_FG;
        this.bg3 = index === 3 ? ON_BG : ROW_BG; this.fg3 = index === 3 ? ON_FG : ROW_FG;
        this.bg4 = index === 4 ? ON_BG : ROW_BG; this.fg4 = index === 4 ? ON_FG : ROW_FG;
        this.bg5 = index === 5 ? ON_BG : ROW_BG; this.fg5 = index === 5 ? ON_FG : ROW_FG;
        this.bg6 = index === 6 ? ON_BG : ROW_BG; this.fg6 = index === 6 ? ON_FG : ROW_FG;
        this.bg7 = index === 7 ? ON_BG : ROW_BG; this.fg7 = index === 7 ? ON_FG : ROW_FG;
    },

    ask(message) {
        var that = this;
        bridge.send(message, function (ok, detail) {
            if (!ok) {
                that.now = 'Kirim gagal';
                that.nowArtist = detail || '?';
            }
        });
    },

    showList(message) {
        var titles = message.a || [];
        var artists = message.b || [];
        this.offset = message.o || 0;
        // Assigning each field by name keeps the binding simple and avoids building the row list
        // dynamically, which the lite framework does not re-render reliably.
        this.r0 = titles[0] || ''; this.a0 = artists[0] || ''; this.v0 = titles.length > 0;
        this.r1 = titles[1] || ''; this.a1 = artists[1] || ''; this.v1 = titles.length > 1;
        this.r2 = titles[2] || ''; this.a2 = artists[2] || ''; this.v2 = titles.length > 2;
        this.r3 = titles[3] || ''; this.a3 = artists[3] || ''; this.v3 = titles.length > 3;
        this.r4 = titles[4] || ''; this.a4 = artists[4] || ''; this.v4 = titles.length > 4;
        this.r5 = titles[5] || ''; this.a5 = artists[5] || ''; this.v5 = titles.length > 5;
        this.r6 = titles[6] || ''; this.a6 = artists[6] || ''; this.v6 = titles.length > 6;
        this.r7 = titles[7] || ''; this.a7 = artists[7] || ''; this.v7 = titles.length > 7;
        // A new page means the highlighted index no longer refers to the same track.
        this.mark(-1);
        this.hasPrev = this.offset > 0;
        this.hasNext = message.m ? true : false;
        if (titles.length === 0) {
            this.now = 'Daftar kosong';
            this.nowArtist = '';
        }
    },

    pick(index) {
        this.now = 'Memutar…';
        this.nowArtist = '';
        this.mark(index);
        this.ask({ t: 'pl', i: index });
    },

    s0() { this.pick(0); },
    s1() { this.pick(1); },
    s2() { this.pick(2); },
    s3() { this.pick(3); },
    s4() { this.pick(4); },
    s5() { this.pick(5); },
    s6() { this.pick(6); },
    s7() { this.pick(7); },

    nextPage() { this.ask({ t: 'ls', o: this.offset + PAGE }); },

    prevPage() {
        var back = this.offset - PAGE;
        this.ask({ t: 'ls', o: back < 0 ? 0 : back });
    },

    refreshNow() {
        this.now = 'Memuat…';
        this.nowArtist = '';
        this.ask({ t: 'np' });
    },

    toggle() { this.ask({ t: 'pp' }); },

    cycleRepeat() { this.ask({ t: 'rp' }); },

    toggleLike() { this.ask({ t: 'lk' }); },

    nextTrack() {
        this.now = 'Memuat…';
        this.nowArtist = '';
        this.ask({ t: 'nx' });
    },

    prevTrack() {
        this.now = 'Memuat…';
        this.nowArtist = '';
        this.ask({ t: 'pv' });
    }
};
