extends RefCounted
# Data cerita. type: use = datangi/ambil, puzzle, survive, stare (sorot hantu), exit.

static func t(id: String, x: float, z: float, prop: String, label: String, extra: Dictionary = {}) -> Dictionary:
    var d := {"id": id, "pos": Vector3(x, 0, z), "prop": prop, "name": label}
    d.merge(extra)
    return d

static func get_map(map_id: int) -> Dictionary:
    match map_id:
        1:
            return _forest()
        2:
            return _cemetery()
        3:
            return _hospital()
        _:
            return _village()

static func _village() -> Dictionary:
    return {
        "title": "SESAJEN TERAKHIR",
        "intro": [
            ["REKAMAN • PAK KARTO", "Kalau kau dengar ini... jangan datang sendirian ke desa."],
            ["REKAMAN • PAK KARTO", "Setiap malam ada perempuan menangis. Suaranya dari sumur tua."],
            ["KAMU", "Pak Karto sudah seminggu hilang. Aku harus cari rumahnya."]],
        "ending": [
            ["CATATAN TERAKHIR", "Dia dikurung di gudang tua. Kami semua tahu, dan kami diam."],
            ["KAMU", "Pak Karto menyimpan rahasia itu bertahun-tahun..."],
            ["CATATAN TERAKHIR", "Penjaga Hutan Larangan yang membawanya ke gudang. Cari dia."]],
        "steps": [
            {"type": "use", "text": "Cari rumah Pak Karto", "targets": [
                t("rumah", -21, -9.4, "spot", "Rumah Pak Karto", {"line": ["REKAMAN • PAK KARTO", "Buku catatanku ada di dalam rumah, di atas meja. Baca baik-baik."]})]},
            {"type": "use", "text": "Temukan buku catatan", "targets": [
                t("buku", -22.2, -13.6, "book", "Buku Catatan", {"note": "Catatan harian Pak Karto.", "pages": [
                    "3 Januari 1941\n\nTangisan itu terdengar lagi dari sumur. Istriku bilang itu cuma angin. Aku tahu itu bukan angin.",
                    "9 Januari 1941\n\nKepala desa menyuruh kami diam soal gudang tua. Kuncinya dia simpan sendiri di rumahnya.",
                    "14 Januari 1941\n\nTiga orang hilang. Yang tersisa hanya sobekan kain.\n\nUrutannya: PUTIH, lalu MERAH, lalu HITAM.",
                    "20 Januari 1941\n\nKalau aku tidak kembali: sesajen yang benar ada di bawah BERINGIN. Jangan sentuh yang di jalan atau di pagar."]})]},
            {"type": "use", "text": "Cari kunci gudang di rumah kepala desa", "targets": [
                t("kunci", 21.0, -13.6, "key", "Kunci Gudang", {"note": "Kunci berkarat dari rumah kepala desa."})]},
            {"type": "use", "text": "Temukan 3 potongan kain korban", "targets": [
                t("kain_putih", 15, 11.5, "cloth", "Kain Putih", {"color": Color(0.9, 0.9, 0.85), "note": "Sobekan kain putih di dekat sumur."}),
                t("kain_merah", -17, 14, "cloth", "Kain Merah", {"color": Color(0.8, 0.05, 0.08), "note": "Kain merah, baunya anyir."}),
                t("kain_hitam", 20, -5, "cloth", "Kain Hitam", {"color": Color(0.12, 0.1, 0.14), "note": "Kain hitam bekas pengikat."})]},
            {"type": "use", "text": "Periksa sumur tua", "targets": [
                t("sumur", 15, 9.8, "spot", "Sumur Tua", {"line": ["SUARA DARI SUMUR", "Kembalikan... urutannya..."]})]},
            {"type": "puzzle", "text": "Pecahkan petunjuk di sumur", "targets": [t("ukiran", 15, 9.8, "spot", "Ukiran Sumur")],
                "puzzle": {"question": "Susun kain sesuai buku catatan.", "options": ["KAIN MERAH", "KAIN HITAM", "KAIN PUTIH"], "answer": [2, 0, 1]}},
            {"type": "use", "text": "Cari sesajen yang benar", "targets": [
                t("sesajen_jalan", 0, -15, "offering", "Sesajen di Jalan", {"wrong": true}),
                t("sesajen_pagar", 11, 24, "offering", "Sesajen di Pagar", {"wrong": true}),
                t("sesajen", -23, 17.2, "offering", "Sesajen Keramat", {"note": "Sesajen dari bawah beringin."})]},
            {"type": "use", "text": "Letakkan sesajen di sumur", "targets": [
                t("letak", 15, 9.8, "spot", "Sumur Tua", {"line": ["KUNTILANAK", "Hihihi... sekarang giliranmu..."]})]},
            {"type": "survive", "text": "Bertahan dari kuntilanak", "seconds": 45.0},
            {"type": "exit", "text": "Kabur ke gerbang desa"}]}

static func _forest() -> Dictionary:
    return {
        "title": "JANGAN MENENGOK",
        "intro": [
            ["KAMU", "Catatan Pak Karto menyebut penjaga hutan. Dia juga hilang."],
            ["RADIO RUSAK", "...pos jaga... jangan ikuti suara... yang memanggil namamu..."]],
        "ending": [
            ["PENJAGA HUTAN", "Kamu menemukanku. Tapi kita tidak boleh lama di sini."],
            ["PENJAGA HUTAN", "Ada nama di petaku: SARINAH. Makamnya di kuburan tua."],
            ["PENJAGA HUTAN", "Sejak kamu masuk hutan... sesuatu sudah mengikutimu."]],
        "steps": [
            {"type": "use", "text": "Temukan pos penjaga hutan", "targets": [
                t("pos", -7.4, 2, "spot", "Pos Jaga", {"line": ["RADIO RUSAK", "Peta lama... di dekat batang kayu sebelah timur jalan..."]})]},
            {"type": "use", "text": "Cari peta jalur lama", "targets": [
                t("peta", 6, 12, "paper", "Peta Jalur Lama", {"note": "Ikuti kain merah. Jangan percaya suara minta tolong di barat."})]},
            {"type": "use", "text": "Ikuti tanda kain merah", "order": true, "targets": [
                t("tanda1", 2.4, 18, "ribbon", "Tanda 1"), t("tanda2", -2.4, 7, "ribbon", "Tanda 2"),
                t("tanda3", 2.4, -3, "ribbon", "Tanda 3"), t("tanda4", -2.4, -15, "ribbon", "Tanda 4")]},
            {"type": "use", "text": "Temukan 3 lonceng tua", "targets": [
                t("lonceng1", -22, 14, "bell", "Lonceng Rendah", {"sound": "bell0", "note": "Nada RENDAH."}),
                t("lonceng2", 21, 18, "bell", "Lonceng Sedang", {"sound": "bell1", "note": "Nada SEDANG."}),
                t("lonceng3", -18, -16, "bell", "Lonceng Tinggi", {"sound": "bell2", "note": "Nada TINGGI."}),
                t("palsu", -24, -4, "spot", "Suara Minta Tolong", {"wrong": true})]},
            {"type": "use", "text": "Cari bahan bakar generator", "targets": [
                t("bensin", 23, -12, "fuel", "Jeriken Solar", {"note": "Cukup untuk menyalakan generator."})]},
            {"type": "use", "text": "Hidupkan generator", "targets": [
                t("genset", 4, -5, "generator", "Generator", {"sound": "static", "line": ["KAMU", "Menyala! Jalur ke persembunyian terlihat."]})]},
            {"type": "use", "text": "Temukan persembunyian penjaga", "targets": [
                t("sembunyi", 12, -17.2, "paper", "Pesan Penjaga", {"note": "Bunyikan: TINGGI, RENDAH, SEDANG, RENDAH."})]},
            {"type": "puzzle", "text": "Buka kunci dengan bunyi lonceng", "targets": [t("peti", 12, -17.2, "spot", "Pintu Rahasia")],
                "puzzle": {"question": "Bunyikan lonceng sesuai pesan penjaga.", "options": ["RENDAH", "SEDANG", "TINGGI"], "answer": [2, 0, 1, 0], "sounds": ["bell0", "bell1", "bell2"]}},
            {"type": "survive", "text": "Hindari makhluk merangkak", "seconds": 40.0},
            {"type": "exit", "text": "Temukan jalan keluar hutan"}]}

static func _cemetery() -> Dictionary:
    return {
        "title": "NAMA YANG BELUM MATI",
        "intro": [
            ["KAMU", "SARINAH. Nama itu ada di buku Pak Karto dan di peta hutan."],
            ["KAMU", "Makamnya tidak pernah diziarahi. Aku harus tahu kenapa."]],
        "ending": [
            ["SURAT SARINAH", "Aku dikurung di gudang desa, lalu dibawa lewat hutan."],
            ["SURAT SARINAH", "Di sini mereka menguburku tanpa nama, sebelum aku mati."],
            ["KAMU", "Desa, hutan, makam... semuanya tentang satu orang. Namanya akan kutulis."]],
        "steps": [
            {"type": "use", "text": "Temukan pintu masuk pemakaman", "targets": [
                t("masuk", 0, 21, "spot", "Gapura Makam", {"line": ["KAMU", "Rumah penjaga makam ada di sebelah barat gapura."]})]},
            {"type": "use", "text": "Cari kunci di rumah penjaga makam", "targets": [
                t("kuncimakam", -12.6, 29.2, "key", "Kunci Cungkup", {"note": "Kunci dari penjaga makam. Di gantungannya: SARINAH, KARTA, WIRYA."})]},
            {"type": "use", "text": "Baca 3 nisan sesuai catatan", "targets": [
                t("nisan1", -10, 8.5, "paper", "Nisan KARTA", {"note": "KARTA, wafat 1938."}),
                t("nisan2", 10, -9.5, "paper", "Nisan WIRYA", {"note": "WIRYA, wafat 1931."}),
                t("nisan3", -15, -14.5, "paper", "Nisan SARINAH", {"note": "SARINAH, tertulis 1941. Tanahnya kosong."})]},
            {"type": "puzzle", "text": "Cocokkan tiga nama", "targets": [t("papan", 0, 0, "spot", "Papan Nama")],
                "puzzle": {"question": "Sebut nama sesuai gantungan kunci.", "options": ["WIRYA", "DARMA", "SARINAH", "MINAH", "KARTA"], "answer": [2, 4, 0]}},
            {"type": "use", "text": "Temukan bunga kamboja", "targets": [
                t("bunga", 21.5, 8.5, "flower", "Bunga Kamboja", {"note": "Kamboja segar, padahal pohonnya mati."})]},
            {"type": "use", "text": "Temukan makam tanpa nama", "targets": [
                t("tanpanama", 20, -24.5, "paper", "Makam Tanpa Nama", {"note": "Ukiran: urutkan dari yang paling dulu pergi."})]},
            {"type": "puzzle", "text": "Periksa cungkup: teka-teki tanggal", "targets": [t("cungkup", 0, -1, "spot", "Cungkup Keramat")],
                "puzzle": {"question": "Urutkan dari yang paling dulu wafat (lihat nisan di Tas).", "options": ["KARTA", "SARINAH", "WIRYA"], "answer": [2, 0, 1]}},
            {"type": "use", "text": "Temukan peninggalan di makam", "targets": [
                t("tusuk", -20, -24.5, "relic", "Tusuk Konde Sarinah", {"note": "Peninggalan Sarinah."})]},
            {"type": "stare", "text": "Hadapi pocong: sorot dengan senter", "seconds": 7.0},
            {"type": "exit", "text": "Kabur sebelum fajar!", "limit": 90.0}]}

static func _hospital() -> Dictionary:
    return {
        "title": "PASIEN KAMAR TUJUH",
        "intro": [
            ["KAMU", "Surat Sarinah menyebut sebuah rumah sakit tua di pinggir Garut."],
            ["REKAMAN • SUSTER LASTRI", "Jam dua belas malam, bel kamar tujuh berbunyi. Padahal kamarnya kosong."],
            ["KAMU", "Aku harus masuk dan mencari berkasnya."]],
        "ending": [
            ["BERKAS PASIEN", "Nama: Sarinah. Dibawa dalam keadaan hidup. Dicatat sebagai meninggal."],
            ["SUSTER LASTRI", "Aku yang menandatanganinya... Maafkan aku."],
            ["KAMU", "Sekarang semua orang akan tahu namanya."]],
        "steps": [
            {"type": "use", "text": "Masuk dan periksa meja resepsionis", "targets": [
                t("resepsionis", -6, 10.8, "spot", "Meja Resepsionis", {"line": ["REKAMAN • SUSTER LASTRI", "Buku registrasi ada di samping meja. Jangan masuk kamar mayat sendirian."]})]},
            {"type": "use", "text": "Baca buku registrasi", "targets": [
                t("registrasi", -3.4, 9.6, "book", "Buku Registrasi", {"note": "Registrasi pasien 1941.", "pages": [
                    "Registrasi Pasien, 1941\n\nKamar 1 sampai 6: terisi.\nKamar 7: nama dicoret dengan tinta merah.",
                    "Catatan jaga malam\n\nListrik mati sejak pukul sebelas. Solar cadangan disimpan di UGD. Genset ada di ruang belakang.",
                    "Catatan kepala perawat\n\nKunci ruang arsip dititipkan di apotek. Jangan berikan kepada siapa pun."]})]},
            {"type": "use", "text": "Cari kunci arsip di apotek", "targets": [
                t("kunci_arsip", -12, -2.5, "key", "Kunci Arsip", {"note": "Kunci kecil berlabel ARSIP."})]},
            {"type": "use", "text": "Ambil solar di UGD", "targets": [
                t("solar", 12, 2, "fuel", "Jeriken Solar", {"note": "Masih penuh. Untuk genset di ruang belakang."})]},
            {"type": "use", "text": "Nyalakan genset", "targets": [
                t("genset_rs", -9, -22, "generator", "Genset", {"sound": "static", "line": ["KAMU", "Menyala. Sekarang berkasnya bisa dicari."]})]},
            {"type": "use", "text": "Kumpulkan 3 lembar berkas", "targets": [
                t("berkas1", -11.5, -14, "paper", "Berkas Lembar 1", {"note": "Lembar 1 (Bangsal)\n\nAngka pertama kode lemari: 7."}),
                t("berkas2", 8, -1.5, "paper", "Berkas Lembar 2", {"note": "Lembar 2 (UGD)\n\nAngka kedua kode lemari: 1."}),
                t("berkas3", 11.5, -14, "paper", "Berkas Lembar 3", {"note": "Lembar 3 (Ruang Operasi)\n\nAngka ketiga kode lemari: 4."})]},
            {"type": "puzzle", "text": "Buka lemari arsip di apotek", "targets": [t("lemari", -5, 4.4, "spot", "Lemari Arsip")],
                "puzzle": {"question": "Masukkan kode tiga angka (lihat berkas di Tas).", "options": ["1", "3", "4", "7", "9"], "answer": [3, 0, 2]}},
            {"type": "use", "text": "Ambil gelang pasien di kamar mayat", "targets": [
                t("gelang", 11, -21, "relic", "Gelang Kamar 7", {"note": "Gelang pasien bertuliskan SARINAH."})]},
            {"type": "survive", "text": "Bertahan dari suster jaga", "seconds": 45.0},
            {"type": "exit", "text": "Kabur lewat gerbang rumah sakit"}]}
