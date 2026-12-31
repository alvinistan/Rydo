package app.marketplace.notifications;

import java.io.IOException;
import java.io.InputStream;
import java.io.UncheckedIOException;
import java.util.List;
import java.util.Map;
import java.util.function.Function;
import java.util.stream.Collectors;
import org.springframework.stereotype.Component;
import tools.jackson.core.type.TypeReference;
import tools.jackson.databind.json.JsonMapper;

/** The words of all notifications, from the files {@code notifications/en.json}, {@code ta.json} and {@code si.json}. */
@Component
class Texts {

    static final List<String> LANGUAGES = List.of("en", "ta", "si");

    /** @param text empty for words that only stand inside other texts */
    record Template(String title, String text) {}

    record Text(String title, String text) {}

    private final Map<String, Map<String, Template>> templates;

    Texts(JsonMapper json) {
        templates = LANGUAGES.stream().collect(Collectors.toMap(language -> language, language -> read(json, language)));
    }

    /** @param values the parts of the text, for a language */
    Map<String, Text> of(String code, Function<String, Object[]> values) {
        return LANGUAGES.stream().collect(Collectors.toMap(language -> language, language -> {
            var template = template(language, code);
            var parts = values.apply(language);
            return new Text(template.title().formatted(parts), template.text().formatted(parts));
        }));
    }

    String word(String language, String code, Object... values) {
        return template(language, code).title().formatted(values);
    }

    Map<String, Template> all(String language) {
        return templates.get(language);
    }

    private Template template(String language, String code) {
        var found = templates.get(language).get(code);
        if (found == null) {
            throw new IllegalArgumentException("No text for " + code + " in " + language);
        }
        return found;
    }

    private static Map<String, Template> read(JsonMapper json, String language) {
        try (InputStream file = Texts.class.getResourceAsStream("/notifications/" + language + ".json")) {
            return json.readValue(file, new TypeReference<Map<String, Template>>() {});
        } catch (IOException e) {
            throw new UncheckedIOException(e);
        }
    }
}
