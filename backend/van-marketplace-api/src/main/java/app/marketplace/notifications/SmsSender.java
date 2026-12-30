package app.marketplace.notifications;

/** Sends one text message. The provider is chosen by configuration; a real one for Sri Lanka is not chosen yet. */
public interface SmsSender {

    /** @throws app.marketplace.common.error.ApiException if the message cannot be sent */
    void send(String phone, String text);
}
