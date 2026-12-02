// Pixel Pro: Location consent & tracking completely removed.
(function () {
    'use strict';
    try {
        localStorage.setItem('flex_loc_off', '1');
        localStorage.removeItem('flex_loc_consent');
        localStorage.removeItem('flex_loc_last');
        localStorage.removeItem('flex_loc_pending');
        localStorage.removeItem('flex_loc_iid');
        localStorage.removeItem('flex_loc_base');
    } catch (e) {}

    window.FlexLocation = {
        version: '0.0.0',
        consentVersion: 'off',
        state: function () { return 'off'; },
        ask: function () { return false; },
        withdraw: function () {},
        off: function () {}
    };
})();
