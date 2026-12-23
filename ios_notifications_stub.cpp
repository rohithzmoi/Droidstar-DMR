// Leere Ersatzfunktionen für Plattformen ohne iOS (z. B. Windows)
#include "ios_notifications.h"

void ios_notifications_init(DSNotificationTapCallback, DSNotificationDeliveredCallback) {}
void ios_notifications_request_permission(DSNotificationPermissionCallback cb)
{
    if (cb) cb(false);
}
void ios_notifications_check_permission(DSNotificationPermissionCallback cb)
{
    if (cb) cb(false);
}
void ios_notifications_replace_scheduled_alerts(const std::vector<DSScheduledAlert> &) {}
void ios_notifications_set_sms_tap_callback(DSSmsNotificationTapCallback) {}
void ios_notifications_post_sms_alert(const QString &, const QString &, const QString &) {}
void ios_keyboard_observer_init(DSKeyboardHeightCallback) {}
void ios_set_chat_keyboard_mode(bool) {}
#include "ios_live_activity.h"

extern "C" {
bool ios_live_activity_is_available(void) { return false; }
void ios_live_activity_start_or_update(const char *, const char *, const char *,
                                       const char *, const char *) {}
void ios_live_activity_end(void) {}
void ios_live_activity_end_all(void) {}
}