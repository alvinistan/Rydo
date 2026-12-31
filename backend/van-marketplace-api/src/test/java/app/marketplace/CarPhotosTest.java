package app.marketplace;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import app.marketplace.common.files.PrivateFiles;
import java.awt.Color;
import java.awt.image.BufferedImage;
import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.HexFormat;
import java.util.List;
import javax.imageio.ImageIO;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;

/** What passengers see of the car and its owner. */
class CarPhotosTest extends CarBookingSteps {

    @Autowired
    PrivateFiles files;

    @BeforeEach
    void realPictures() throws Exception {
        for (var view : List.of("LEFT", "FRONT")) {
            jdbc.sql("UPDATE vehicle_images SET storage_key = ? WHERE view_type = ? AND vehicle_id = (SELECT vehicle_id FROM cs_trips WHERE id = ?::uuid)")
                    .params(files.save("vehicle-images", sideways()), view, trip).update();
        }
        jdbc.sql("UPDATE driver_documents SET storage_key = ? WHERE document_type = 'PHOTO' AND driver_id = ?::uuid").params(files.save("driver-documents", sideways()), driver()).update();
    }

    @Test
    void everybodySeesTheCarButNotItsPlate() throws Exception {
        var answer = mvc.perform(get(ofTrip("photos/LEFT"))).andExpect(status().isOk()).andReturn().getResponse();
        assertThat(answer.getContentType()).isEqualTo("image/jpeg");
        assertThat(answer.getHeader("Cache-Control")).contains("private");
        var picture = ImageIO.read(new ByteArrayInputStream(answer.getContentAsByteArray()));
        // Smaller, upright, and without what the camera wrote.
        assertThat(List.of(picture.getWidth(), picture.getHeight())).isEqualTo(List.of(480, 960));
        assertThat(new Color(picture.getRGB(240, 100)).getRed()).isGreaterThan(200);
        assertThat(new Color(picture.getRGB(240, 860)).getBlue()).isGreaterThan(200);
        assertThat(new String(answer.getContentAsByteArray(), StandardCharsets.ISO_8859_1)).doesNotContain("Exif");
        for (var view : List.of("FRONT", "BACK")) {
            mvc.perform(get(ofTrip("photos/" + view))).andExpect(status().isBadRequest());
        }
        // A file that is no picture
        mvc.perform(get(ofTrip("photos/RIGHT"))).andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("PHOTO_NOT_FOUND"));
    }

    @Test
    void onlyPeopleWithALoginSeeTheOwner() throws Exception {
        mvc.perform(get(ofTrip("owner-photo"))).andExpect(status().isUnauthorized());
        as(passenger, get(ofTrip("owner-photo"))).andExpect(status().isOk());
        jdbc.sql("UPDATE driver_documents SET status = 'REJECTED' WHERE document_type = 'PHOTO' AND driver_id = ?::uuid").param(driver()).update();
        as(passenger, get(ofTrip("owner-photo"))).andExpect(status().isNotFound());
    }

    @Test
    void nothingIsShownOfATripThatIsNotOnSale() throws Exception {
        as(owner, post(MINE + "/" + trip + "/unpublish")).andExpect(status().isOk());
        mvc.perform(get(ofTrip("photos/LEFT"))).andExpect(status().isNotFound());
        as(passenger, get(ofTrip("owner-photo"))).andExpect(status().isNotFound());
    }

    @Test
    void thePassengerFindsTheCarUntilTheTripIsOver() throws Exception {
        var held = held(person("PASSENGER"), 3);
        var booking = paid(passenger, 1);
        for (var photo : List.of("CAR", "OWNER")) {
            as(passenger, get(BOOKINGS + "/" + booking + "/photos/" + photo)).andExpect(status().isOk());
            for (var stranger : List.of(owner, admin, person("PASSENGER"))) {
                as(stranger, get(BOOKINGS + "/" + booking + "/photos/" + photo)).andExpect(status().isNotFound());
            }
            as(passenger, get(BOOKINGS + "/" + held + "/photos/" + photo)).andExpect(status().isNotFound());
        }
        departs("-9 hours");
        as(owner, post(MINE + "/" + trip + "/start")).andExpect(status().isOk());
        as(passenger, get(BOOKINGS + "/" + booking + "/photos/CAR")).andExpect(status().isOk());
        as(owner, post(MINE + "/" + trip + "/complete").content("{\"absent\": []}")).andExpect(status().isOk());
        as(passenger, get(BOOKINGS + "/" + booking + "/photos/CAR")).andExpect(status().isNotFound());
    }

    private String ofTrip(String what) {
        return "/api/v1/car-sharing/trips/" + trip + "/" + what;
    }

    /** 2000 by 1000, red on the left. The camera says that the left side is the top (EXIF orientation 6). */
    private static byte[] sideways() throws IOException {
        var picture = new BufferedImage(2000, 1000, BufferedImage.TYPE_INT_RGB);
        var pen = picture.createGraphics();
        pen.setColor(Color.RED);
        pen.fillRect(0, 0, 1000, 1000);
        pen.setColor(Color.BLUE);
        pen.fillRect(1000, 0, 1000, 1000);
        pen.dispose();
        var jpeg = new ByteArrayOutputStream();
        ImageIO.write(picture, "jpeg", jpeg);
        var out = new ByteArrayOutputStream();
        out.write(jpeg.toByteArray(), 0, 2);
        out.writeBytes(HexFormat.of().parseHex("FFE10022" + "457869660000" + "4D4D002A00000008" + "0001" + "0112000300000001" + "00060000" + "00000000"));
        out.write(jpeg.toByteArray(), 2, jpeg.size() - 2);
        return out.toByteArray();
    }
}
