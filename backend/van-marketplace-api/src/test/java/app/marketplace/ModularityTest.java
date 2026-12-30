package app.marketplace;

import static org.assertj.core.api.Assertions.assertThat;

import java.nio.file.Path;
import java.util.Arrays;
import java.util.Set;
import java.util.TreeMap;
import java.util.TreeSet;
import org.junit.jupiter.api.Test;
import org.springframework.modulith.ApplicationModule;
import org.springframework.modulith.core.ApplicationModules;
import tools.jackson.databind.json.JsonMapper;

class ModularityTest {

    @Test
    void modulesCallOnlyWhatTheyDeclare() {
        ApplicationModules.of(MarketplaceApplication.class).verify();
    }

    /** modules.json is what the documentation is generated from, so the code must agree with it. */
    @Test
    void codeMatchesTheDocumentedModules() throws Exception {
        var documented = new JsonMapper().readTree(Path.of("../../docs/database/design/modules.json").toFile());
        var expected = new TreeMap<String, Set<String>>();
        for (var module : documented.properties()) {
            var uses = new TreeSet<String>();
            module.getValue().get("uses").forEach(use -> uses.add(use.asString()));
            if (!module.getKey().equals("common")) {
                uses.add("common");
            }
            expected.put(module.getKey(), uses);
        }

        var actual = new TreeMap<String, Set<String>>();
        var folders = Path.of("src/main/java/app/marketplace").toFile().listFiles(java.io.File::isDirectory);
        for (var folder : folders) {
            var info = Class.forName("app.marketplace." + folder.getName() + ".package-info");
            var declared = info.getAnnotation(ApplicationModule.class).allowedDependencies();
            actual.put(folder.getName(), new TreeSet<>(Arrays.asList(declared)));
        }

        assertThat(actual).isEqualTo(expected);
    }
}
