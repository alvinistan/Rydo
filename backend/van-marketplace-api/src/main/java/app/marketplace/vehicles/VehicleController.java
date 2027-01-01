package app.marketplace.vehicles;

import app.marketplace.common.files.DocumentView;
import app.marketplace.vehicles.VehicleDto.AssignInput;
import app.marketplace.vehicles.VehicleDto.DocumentType;
import app.marketplace.vehicles.VehicleDto.Input;
import app.marketplace.vehicles.VehicleDto.LayoutInput;
import app.marketplace.vehicles.VehicleDto.PhotoView;
import app.marketplace.vehicles.VehicleDto.StatusInput;
import app.marketplace.vehicles.VehicleDto.TemplateView;
import app.marketplace.vehicles.VehicleDto.View;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RequestPart;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;

/** The vehicles of the company of the person who is logged in. A vehicle of another company answers 404. */
@RestController
@RequestMapping("/api/v1/vehicles")
@Tag(name = "Vehicles")
class VehicleController {

    private final Vehicles vehicles;
    private final VehicleDrivers drivers;

    VehicleController(Vehicles vehicles, VehicleDrivers drivers) {
        this.vehicles = vehicles;
        this.drivers = drivers;
    }

    @GetMapping
    @Operation(operationId = "listVehicles", summary = "The vehicles of my company")
    List<View> list() {
        return vehicles.mine();
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(operationId = "addVehicle", summary = "Register a vehicle. It starts with a usual seat layout")
    View add(@Valid @RequestBody Input input) {
        return vehicles.add(input);
    }

    @GetMapping("/seat-templates")
    @Operation(operationId = "listSeatTemplates", summary = "Seat layouts to start from, for this number of passenger seats")
    List<TemplateView> templates(@RequestParam @Min(1) @Max(60) int seats) {
        return Vehicles.templates(seats);
    }

    @GetMapping("/{id}")
    @Operation(operationId = "getVehicle", summary = "One vehicle of my company")
    View get(@PathVariable UUID id) {
        return vehicles.mine(id);
    }

    @PutMapping("/{id}")
    @Operation(operationId = "updateVehicle", summary = "Change the details. After approval, model, number, year and seats are fixed")
    View update(@PathVariable UUID id, @Valid @RequestBody Input input) {
        return vehicles.update(id, input);
    }

    @DeleteMapping("/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Operation(operationId = "retireVehicle", summary = "The vehicle was sold or is no longer used")
    void retire(@PathVariable UUID id) {
        vehicles.retire(id);
    }

    @PutMapping("/{id}/status")
    @Operation(operationId = "changeVehicleStatus", summary = "In use, or not available, for example during a repair")
    View status(@PathVariable UUID id, @Valid @RequestBody StatusInput input) {
        return vehicles.changeStatus(id, input.status());
    }

    @PutMapping("/{id}/seat-layout")
    @Operation(operationId = "saveSeatLayout", summary = "The usual layout: where the seats are, which are for ladies and which are not for sale. Trips that are on sale keep their seats")
    View layout(@PathVariable UUID id, @Valid @RequestBody LayoutInput input) {
        return vehicles.changeLayout(id, input.seats());
    }

    @PostMapping(path = "/{id}/documents", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(operationId = "addVehicleDocument", summary = "Send a paper: JPEG, PNG or PDF, up to 10 MB. Insurance and licences need their end date")
    DocumentView addDocument(
            @PathVariable UUID id, @RequestParam DocumentType type, @RequestParam(required = false) LocalDate expiresOn, @RequestPart MultipartFile file) {
        return vehicles.addDocument(id, type, file, expiresOn);
    }

    @GetMapping("/{id}/documents/{documentId}")
    @Operation(operationId = "openVehicleDocument", summary = "A paper of my vehicle")
    ResponseEntity<byte[]> openDocument(@PathVariable UUID id, @PathVariable UUID documentId) {
        return vehicles.openDocument(id, documentId);
    }

    @PutMapping(path = "/{id}/images/{view}", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    @Operation(operationId = "saveVehiclePhoto", summary = "A photo from one side, as JPEG. It replaces the one before")
    View savePhoto(@PathVariable UUID id, @PathVariable PhotoView view, @RequestPart MultipartFile file) {
        return vehicles.savePhoto(id, view, file);
    }

    @GetMapping("/{id}/images/{view}")
    @Operation(operationId = "openVehiclePhoto", summary = "A photo of my vehicle")
    ResponseEntity<byte[]> openPhoto(@PathVariable UUID id, @PathVariable PhotoView view) {
        return vehicles.openPhoto(id, view);
    }

    @PostMapping("/{id}/submit")
    @Operation(operationId = "submitVehicle", summary = "Send the vehicle for checking. It needs its papers and six photos")
    View submit(@PathVariable UUID id) {
        return vehicles.submit(id);
    }

    @PostMapping("/{id}/driver-assignments/primary")
    @Operation(operationId = "assignMainDriver", summary = "Who drives this vehicle. Replaces the main driver from that day")
    View assignPrimary(@PathVariable UUID id, @Valid @RequestBody AssignInput input) {
        return drivers.assign(id, "PRIMARY", input);
    }

    @PostMapping("/{id}/driver-assignments/backup")
    @Operation(operationId = "assignBackupDriver", summary = "Who can step in")
    View assignBackup(@PathVariable UUID id, @Valid @RequestBody AssignInput input) {
        return drivers.assign(id, "BACKUP", input);
    }

    @DeleteMapping("/{id}/driver-assignments/{assignmentId}")
    @Operation(operationId = "endDriverAssignment", summary = "End it now. Earlier drivers stay in the history")
    View end(@PathVariable UUID id, @PathVariable UUID assignmentId) {
        return drivers.remove(id, assignmentId);
    }
}
