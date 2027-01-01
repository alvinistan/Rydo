package app.marketplace.common.config;

import java.util.ArrayList;
import java.util.List;
import java.util.Set;
import org.springframework.beans.factory.InitializingBean;
import org.springframework.core.env.Environment;
import org.springframework.stereotype.Component;

/**
 * Stops a server that would run with development settings. Without APP_ENV the server counts as production, so that a
 * forgotten variable stops it and does not open it.
 */
@Component
class StartupCheck implements InitializingBean {

    private static final Set<String> OPEN = Set.of("development", "test");
    private static final Set<String> CLOSED = Set.of("staging", "production");

    private final Environment settings;

    StartupCheck(Environment settings) {
        this.settings = settings;
    }

    @Override
    public void afterPropertiesSet() {
        var problems = problems();
        if (!problems.isEmpty()) {
            throw new IllegalStateException("The server does not start with these settings: " + String.join("; ", problems)
                    + ". On a development machine, set APP_ENV=development.");
        }
    }

    List<String> problems() {
        var name = value("marketplace.environment");
        if (OPEN.contains(name)) {
            return List.of();
        }
        var problems = new ArrayList<String>();
        if (!CLOSED.contains(name)) {
            problems.add("APP_ENV must be development, test, staging or production");
        }
        if (value("marketplace.security.token-secret").isBlank()) {
            problems.add("TOKEN_SECRET is missing");
        }
        if (value("marketplace.security.data-key").isBlank()) {
            problems.add("DATA_KEY is missing");
        }
        if (Set.of("", "marketplace").contains(value("spring.datasource.password"))) {
            problems.add("DATABASE_PASSWORD is missing or the development one");
        }
        if (value("marketplace.files.directory").startsWith("/tmp")) {
            problems.add("FILES_DIRECTORY must be a folder that is kept and backed up");
        }
        if (value("marketplace.sms.provider").equals("file")) {
            problems.add("SMS_PROVIDER=file would write login codes to a file");
        }
        if (value("marketplace.sms.provider").equals("testers")) {
            if (name.equals("production")) {
                problems.add("SMS_PROVIDER=testers would show login codes on a page");
            } else if (value("marketplace.sms.tester-phones").isBlank()) {
                problems.add("TESTER_PHONES is missing, so nobody could log in");
            }
        }
        if (name.equals("production") && value("springdoc.api-docs.enabled").equals("true")) {
            problems.add("API_DOCS_ENABLED must be off");
        }
        if (name.equals("production") && value("marketplace.payments.provider").equals("sandbox")) {
            problems.add("PAYMENT_PROVIDER=sandbox would confirm bookings without money");
        }
        if (!value("marketplace.website").startsWith("https://")) {
            problems.add("WEBSITE_URL must be the https address of the passenger website");
        }
        if (value("marketplace.allowed-origins").contains("http://")) {
            problems.add("ALLOWED_ORIGINS must list the https addresses of the websites");
        }
        return problems;
    }

    private String value(String name) {
        return settings.getProperty(name, "");
    }
}
