# Vehicle master catalogue

The list of brands, models, model codes, categories and features that owners choose from and passengers search by. Built in Phase 2. The starting data is in the migration `V2__vehicle_catalogue.sql`; after that, admins maintain it on the admin website.

## Rules

- **No seat number is invented.** Every variant starts without one. An admin can record a number for reference only together with its source. The database refuses it otherwise.
- **The catalogue never sets a vehicle's capacity.** The number an admin confirms from the vehicle's own documents (Phase 5) is the only one that limits sales.
- **No model code is called confirmed at the start.** The codes come from the project brief. Confirming one needs a source.
- **A category is chosen, never calculated.** The ranges overlap, so a seat number does not decide the category.
- **Nothing is deleted.** Entries are switched off, because vehicles refer to them. The brand of a model, the model of a variant, short codes and the kind of a feature's value cannot change later.
- **Every admin change is in the audit log** with the values before and after.

## Starting data

| Part | Entries |
|---|---|
| Brands | Suzuki, Toyota, Nissan, Mitsubishi, Daihatsu, Mazda, Mercedes-Benz, Honda |
| Vans | The 17 models of the brief. Dolphin, Hiace and Hiace KDH are separate models, as in the brief and the approved screen |
| Cars for Car Sharing | Prius, Axio, Allion, Vezel. The Wagon R was already in the brief |
| Variants | The model codes and body variants of the brief. Models without a known code have one variant, "Standard" |
| Categories | The 7 categories of the brief |
| Features | 26, in 6 groups, with Tamil and Sinhala names |

**Wagon R:** its variants are marked "to be checked", because the brief says that some examples show four passenger seats without the driver.

**Custom Z code:** still open. Titles on Japanese catalogue sites name [MH55S and MH85S](https://keicars-maniac.com/?p=98881) and [MH95S](https://ucarpac.com/catalog/m008/n078/g62481/I905682) for the 2022 Custom Z, so one code does not identify it. An admin should confirm it from a vehicle's papers.

**Not features:** air conditioning, transmission, passenger seats and luggage are fields of each vehicle, because search and capacity rules need them. They arrive with the vehicles in Phase 5.

## API

| Path | Who | What |
|---|---|---|
| `GET /api/v1/vehicle-catalogue/brands`, `/models?brandId=`, `/variants?modelId=&q=`, `/categories`, `/features` | Everyone | Entries in use. Lists are complete, without pages, because they are short. Apps may keep them for 5 minutes |
| `GET /api/v1/admin/vehicle-catalogue` | Admin | Everything, also what is switched off |
| `POST /api/v1/admin/vehicle-catalogue/{brands,models,variants,categories,features}` | Admin | Add |
| `PUT` the same path with `/{id}` | Admin | Change or switch off |

Error codes: `CATALOGUE_DUPLICATE`, `CATALOGUE_ENTRY_NOT_FOUND`, `SOURCE_REQUIRED`, `MODEL_CODE_REQUIRED`, `CAPACITY_STATUS_MISMATCH`, `SEAT_RANGE_INVALID`, `FIELD_CANNOT_CHANGE`.
