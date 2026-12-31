package app.marketplace.notifications;

import static org.assertj.core.api.Assertions.assertThat;

import java.util.TreeSet;
import java.util.regex.Pattern;
import org.junit.jupiter.api.Test;
import tools.jackson.databind.json.JsonMapper;

class TextsTest {

    private static final Pattern PART = Pattern.compile("%(?:(\\d)\\$)?[sd]");

    private final Texts texts = new Texts(new JsonMapper());

    @Test
    void everyLanguageSaysTheSameThings() {
        for (var language : Texts.LANGUAGES) {
            assertThat(texts.all(language).keySet()).isEqualTo(texts.all("en").keySet());
            texts.all(language).forEach((code, template) -> {
                var english = texts.all("en").get(code);
                assertThat(template.title()).as(code).isNotBlank();
                assertThat(parts(template.title())).as(code + " in " + language).isEqualTo(parts(english.title()));
                assertThat(template.text() == null).as(code).isEqualTo(english.text() == null);
                if (template.text() != null) {
                    assertThat(parts(template.text())).as(code + " in " + language).isEqualTo(parts(english.text()));
                }
            });
        }
    }

    /** Which values a text uses, wherever they stand. */
    private static TreeSet<Integer> parts(String text) {
        var found = new TreeSet<Integer>();
        var next = 1;
        for (var part = PART.matcher(text); part.find();) {
            found.add(part.group(1) == null ? next++ : Integer.parseInt(part.group(1)));
        }
        return found;
    }
}
