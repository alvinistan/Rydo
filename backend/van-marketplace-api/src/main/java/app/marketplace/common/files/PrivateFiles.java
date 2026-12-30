package app.marketplace.common.files;

import app.marketplace.common.security.SecretBox;
import java.io.IOException;
import java.io.UncheckedIOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.UUID;
import java.util.regex.Pattern;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;

/**
 * Keeps files that only their owner and the admins may see. They are encrypted with DATA_KEY before they are written, and
 * they have no address of their own: the API checks each reader. The folder is on this machine; a private S3 bucket takes
 * its place when the AWS account exists.
 */
@Component
public class PrivateFiles {

    private static final Pattern KEY = Pattern.compile("[a-z-]+/[0-9a-f-]{36}");

    private final Path folder;
    private final SecretBox box;

    PrivateFiles(@Value("${marketplace.files.directory}") Path folder, SecretBox box) {
        this.folder = folder;
        this.box = box;
    }

    /** Returns the key to store. The file disappears again if the transaction fails. */
    public String save(String area, byte[] content) {
        var key = area + "/" + UUID.randomUUID();
        var file = path(key);
        try {
            Files.createDirectories(file.getParent());
            Files.write(file, box.seal(content));
        } catch (IOException e) {
            throw new UncheckedIOException(e);
        }
        if (TransactionSynchronizationManager.isSynchronizationActive()) {
            TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
                @Override
                public void afterCompletion(int status) {
                    if (status == STATUS_ROLLED_BACK) {
                        file.toFile().delete();
                    }
                }
            });
        }
        return key;
    }

    public byte[] read(String key) {
        try {
            return box.open(Files.readAllBytes(path(key)));
        } catch (IOException e) {
            throw new UncheckedIOException(e);
        }
    }

    private Path path(String key) {
        if (!KEY.matcher(key).matches()) {
            throw new IllegalArgumentException("Not a file key");
        }
        return folder.resolve(key);
    }
}
