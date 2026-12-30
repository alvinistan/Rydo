package app.marketplace.common.files;

import app.marketplace.common.error.ApiException;
import java.io.ByteArrayOutputStream;
import java.util.Arrays;
import org.springframework.http.HttpStatus;

/** The kinds of file that people may send. The content decides, never the name or what the sender claims. */
public enum FileKind {
    JPEG("image/jpeg", new int[] {0xFF, 0xD8, 0xFF}),
    PNG("image/png", new int[] {0x89, 'P', 'N', 'G', 0x0D, 0x0A, 0x1A, 0x0A}),
    PDF("application/pdf", new int[] {'%', 'P', 'D', 'F', '-'});

    public final String contentType;
    private final int[] start;

    FileKind(String contentType, int[] start) {
        this.contentType = contentType;
        this.start = start;
    }

    public static FileKind of(byte[] content) {
        return Arrays.stream(values()).filter(kind -> kind.matches(content)).findFirst().orElseThrow(() -> new ApiException(
                HttpStatus.UNSUPPORTED_MEDIA_TYPE, "FILE_TYPE_REFUSED", "Send a JPEG or PNG picture, or a PDF."));
    }

    private boolean matches(byte[] content) {
        if (content.length < start.length) {
            return false;
        }
        for (int i = 0; i < start.length; i++) {
            if ((content[i] & 0xFF) != start[i]) {
                return false;
            }
        }
        return true;
    }

    /** Takes out what cameras write into a JPEG, such as the place where the photo was taken. The picture stays as it is. */
    public static byte[] withoutCameraData(byte[] jpeg) {
        if (of(jpeg) != JPEG) {
            throw new ApiException(HttpStatus.UNSUPPORTED_MEDIA_TYPE, "PHOTO_TYPE_REFUSED", "Send photos as JPEG pictures.");
        }
        var out = new ByteArrayOutputStream(jpeg.length);
        out.write(jpeg, 0, 2);
        int at = 2;
        while (at + 4 <= jpeg.length && (jpeg[at] & 0xFF) == 0xFF) {
            int marker = jpeg[at + 1] & 0xFF;
            if (marker == 0xDA) {
                out.write(jpeg, at, jpeg.length - at);
                return out.toByteArray();
            }
            int size = 2 + ((jpeg[at + 2] & 0xFF) << 8 | jpeg[at + 3] & 0xFF);
            if (at + size > jpeg.length) {
                break;
            }
            boolean cameraData = marker >= 0xE1 && marker <= 0xEF && marker != 0xE2 && marker != 0xEE || marker == 0xFE;
            if (!cameraData) {
                out.write(jpeg, at, size);
            }
            at += size;
        }
        throw new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, "FILE_DAMAGED", "The picture is damaged. Please send it again.");
    }
}
