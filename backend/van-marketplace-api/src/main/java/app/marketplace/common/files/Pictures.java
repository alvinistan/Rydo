package app.marketplace.common.files;

import app.marketplace.common.error.ApiException;
import java.awt.Color;
import java.awt.RenderingHints;
import java.awt.geom.AffineTransform;
import java.awt.image.BufferedImage;
import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.time.Duration;
import java.util.Collections;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.Optional;
import javax.imageio.ImageIO;
import org.springframework.http.CacheControl;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.stereotype.Component;

/**
 * Photos that other people may see. They get a small copy that is drawn anew, so it holds nothing of what the camera wrote
 * into the file, such as the place where the photo was taken.
 */
@Component
public class Pictures {

    private static final int LONGEST_SIDE = 960;
    private static final long MOST_PIXELS = 60_000_000;
    private static final int KEPT = 200;

    private final PrivateFiles files;

    /** A key never gets another content, so a copy stays right. */
    private final Map<String, byte[]> copies = Collections.synchronizedMap(new LinkedHashMap<>(16, 0.75f, true) {
        @Override
        protected boolean removeEldestEntry(Map.Entry<String, byte[]> eldest) {
            return size() > KEPT;
        }
    });

    Pictures(PrivateFiles files) {
        this.files = files;
    }

    /** The caller has checked that this reader may see the photo. A file that is no picture counts as none. */
    public ResponseEntity<byte[]> show(Optional<String> key) {
        var picture = key.flatMap(this::copy)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "PHOTO_NOT_FOUND", "There is no such photo."));
        return ResponseEntity.ok().contentType(MediaType.IMAGE_JPEG).cacheControl(CacheControl.maxAge(Duration.ofHours(1)).cachePrivate()).body(picture);
    }

    private Optional<byte[]> copy(String key) {
        var known = copies.get(key);
        if (known != null) {
            return Optional.of(known);
        }
        var made = small(files.read(key));
        made.ifPresent(copy -> copies.put(key, copy));
        return made;
    }

    static Optional<byte[]> small(byte[] content) {
        try (var in = ImageIO.createImageInputStream(new ByteArrayInputStream(content))) {
            var readers = ImageIO.getImageReaders(in);
            if (!readers.hasNext()) {
                return Optional.empty();
            }
            var reader = readers.next();
            try {
                reader.setInput(in, true, true);
                int width = reader.getWidth(0);
                int height = reader.getHeight(0);
                if ((long) width * height > MOST_PIXELS) {
                    return Optional.empty();
                }
                var how = reader.getDefaultReadParam();
                int skip = Math.max(1, Math.max(width, height) / (2 * LONGEST_SIDE));
                how.setSourceSubsampling(skip, skip, 0, 0);
                return Optional.of(draw(reader.read(0, how), turn(content)));
            } finally {
                reader.dispose();
            }
        } catch (IOException | RuntimeException e) {
            // Damaged, or of a kind that Java cannot read.
            return Optional.empty();
        }
    }

    private static byte[] draw(BufferedImage picture, int turn) throws IOException {
        double scale = Math.min(1, (double) LONGEST_SIDE / Math.max(picture.getWidth(), picture.getHeight()));
        int width = Math.max(1, (int) Math.round(picture.getWidth() * scale));
        int height = Math.max(1, (int) Math.round(picture.getHeight() * scale));
        boolean sideways = turn >= 5;
        var copy = new BufferedImage(sideways ? height : width, sideways ? width : height, BufferedImage.TYPE_INT_RGB);
        var pen = copy.createGraphics();
        pen.setColor(Color.WHITE);
        pen.fillRect(0, 0, copy.getWidth(), copy.getHeight());
        pen.setRenderingHint(RenderingHints.KEY_INTERPOLATION, RenderingHints.VALUE_INTERPOLATION_BILINEAR);
        // Where the camera was held another way, the file says how to turn the picture.
        pen.transform(switch (turn) {
            case 2 -> new AffineTransform(-1, 0, 0, 1, width, 0);
            case 3 -> new AffineTransform(-1, 0, 0, -1, width, height);
            case 4 -> new AffineTransform(1, 0, 0, -1, 0, height);
            case 5 -> new AffineTransform(0, 1, 1, 0, 0, 0);
            case 6 -> new AffineTransform(0, 1, -1, 0, height, 0);
            case 7 -> new AffineTransform(0, -1, -1, 0, height, width);
            case 8 -> new AffineTransform(0, -1, 1, 0, 0, width);
            default -> new AffineTransform();
        });
        pen.drawImage(picture, 0, 0, width, height, null);
        pen.dispose();
        var out = new ByteArrayOutputStream();
        ImageIO.write(copy, "jpeg", out);
        return out.toByteArray();
    }

    /** The EXIF orientation of a JPEG, from 1 (upright) to 8. */
    private static int turn(byte[] file) {
        if (FileKind.of(file) != FileKind.JPEG) {
            return 1;
        }
        int at = 2;
        while (at + 4 <= file.length && number(file, at, 1, false) == 0xFF && number(file, at + 1, 1, false) != 0xDA) {
            int size = number(file, at + 2, 2, false);
            if (number(file, at + 1, 1, false) == 0xE1 && size > 16 && number(file, at + 4, 4, false) == 0x45786966) {
                int start = at + 10;
                boolean littleEnd = file[start] == 'I';
                int entries = start + number(file, start + 4, 4, littleEnd);
                for (int i = 0; i < number(file, entries, 2, littleEnd); i++) {
                    int entry = entries + 2 + 12 * i;
                    if (number(file, entry, 2, littleEnd) == 0x0112) {
                        return number(file, entry + 8, 2, littleEnd);
                    }
                }
                return 1;
            }
            at += 2 + size;
        }
        return 1;
    }

    private static int number(byte[] file, int at, int bytes, boolean littleEnd) {
        int value = 0;
        for (int i = 0; i < bytes; i++) {
            value = value << 8 | file[littleEnd ? at + bytes - 1 - i : at + i] & 0xFF;
        }
        return value;
    }
}
