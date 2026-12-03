import router from '@system.router';

// Splash page only. Starting real work on the very first page at launch can freeze the
// watch, so this page does nothing but hand over to pages/main.
export default {
    data: {},
    onShow() {
        setTimeout(function () {
            router.replace({ uri: 'pages/main/main' });
        }, 400);
    }
};
