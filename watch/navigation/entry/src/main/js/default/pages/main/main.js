// Turn-by-turn on the watch: which way to turn, and how far until the turn.
//
// The watch has no network and no map. The iPhone computes the route with Apple Maps, follows the
// position, and sends one short message whenever the picture changes:
//
//   phone -> watch  {t:'nv', m:<0 straight|1 left|2 right|3 u-turn|4 arrive>,
//                    d:'200 m', s:'Jalan X', r:'3.2 km'}
//   watch -> phone  {t:'nv'}   ask for a fresh reading (tap anywhere)
//
// Written for the watch's lite JS engine (JerryScript): plain `var` and `function`, no arrow
// functions, no classes, no template strings.
//
// The arrows are images, not glyphs: the watch's fonts cannot be relied on for arrow shapes, and a
// missing glyph would show as an empty box exactly when you need to read it.

import bridge from '../../common/bridge.js';

var ARROWS = [
    '/common/images/straight.png',
    '/common/images/left.png',
    '/common/images/right.png',
    '/common/images/uturn.png',
    '/common/images/arrive.png'
];

export default {
    data: {
        arrow: ARROWS[4],
        distance: '—',
        street: 'Mulai dari iPhone',
        remaining: ''
    },

    onInit() {
        var that = this;

        bridge.listen(function (message) {
            if (message.t !== 'nv') {
                return;
            }
            var kind = message.m;
            if (typeof kind !== 'number' || kind < 0 || kind > 4) {
                kind = 4;
            }
            that.arrow = ARROWS[kind];
            that.distance = message.d ? message.d : '—';
            that.street = message.s ? message.s : '';
            that.remaining = message.r ? 'sisa ' + message.r : '';
        });

        // Never start the bridge on the app's very first page: pages/index is a plain splash that
        // router.replace()s here, so by now it is safe.
        bridge.start(function (problem) {
            if (problem) {
                that.street = 'Jembatan gagal';
                return;
            }
            that.ask();
        });
    },

    onDestroy() {
        bridge.listen(null);
    },

    ask() {
        var that = this;
        bridge.send({ t: 'nv' }, function (ok) {
            if (!ok) {
                that.street = 'HuaSideload tertutup?';
            }
        });
    },

    refresh() {
        this.ask();
    }
};
