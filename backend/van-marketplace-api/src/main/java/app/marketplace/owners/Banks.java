package app.marketplace.owners;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotNull;
import java.util.List;
import java.util.Map;
import java.util.TreeMap;

/** Banks and finance companies that people in Sri Lanka hold accounts with, by the code used for transfers between banks. */
final class Banks {

    /** Compared with two public lists on 30 December 2026. The bank confirms them before the first payout file. */
    static final Map<String, String> NAMES = new TreeMap<>(Map.ofEntries(
            Map.entry("7010", "Bank of Ceylon"), Map.entry("7038", "Standard Chartered Bank"), Map.entry("7056", "Commercial Bank"),
            Map.entry("7074", "Habib Bank"), Map.entry("7083", "Hatton National Bank"), Map.entry("7092", "HSBC"),
            Map.entry("7108", "Indian Bank"), Map.entry("7117", "Indian Overseas Bank"), Map.entry("7135", "People's Bank"),
            Map.entry("7144", "State Bank of India"), Map.entry("7162", "Nations Trust Bank"), Map.entry("7214", "National Development Bank"),
            Map.entry("7269", "MCB Bank"), Map.entry("7278", "Sampath Bank"), Map.entry("7287", "Seylan Bank"),
            Map.entry("7296", "Public Bank"), Map.entry("7302", "Union Bank of Colombo"), Map.entry("7311", "Pan Asia Bank"),
            Map.entry("7454", "DFCC Bank"), Map.entry("7463", "Amana Bank"), Map.entry("7481", "Cargills Bank"),
            Map.entry("7719", "National Savings Bank"), Map.entry("7728", "Sanasa Development Bank"), Map.entry("7737", "HDFC Bank"),
            Map.entry("7746", "Citizens Development Business Finance"), Map.entry("7755", "Regional Development Bank"),
            Map.entry("7764", "State Mortgage and Investment Bank"), Map.entry("7773", "LB Finance"),
            Map.entry("7782", "Senkadagala Finance"), Map.entry("7816", "Vallibel Finance"), Map.entry("7825", "Central Finance"),
            Map.entry("7852", "Alliance Finance"), Map.entry("7861", "LOLC Finance"), Map.entry("7870", "Commercial Credit and Finance"),
            Map.entry("7898", "Merchant Bank of Sri Lanka and Finance"), Map.entry("7913", "Mercantile Investments and Finance"),
            Map.entry("7922", "People's Leasing and Finance")));

    private Banks() {}

    @Schema(name = "Bank")
    record Bank(@NotNull String code, @NotNull String name) {}

    static List<Bank> all() {
        return NAMES.entrySet().stream().map(bank -> new Bank(bank.getKey(), bank.getValue()))
                .sorted(java.util.Comparator.comparing(Bank::name)).toList();
    }
}
