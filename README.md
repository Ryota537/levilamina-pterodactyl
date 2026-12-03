# LeviLamina di Pterodactyl

Untuk node Wings Linux x86_64. Build menghasilkan dua image dengan lip Linux 0.41.1 dan Wine yang sama. Tahap build memicu lip untuk mengunduh dan memverifikasi Wine melalui paket lokal dengan hook Windows sederhana. Hanya direktori Wine yang disalin ke image akhir di /opt/lip-wine. Saat instalasi dan runtime, lip mengaksesnya melalui symlink dalam direktori sementara, tanpa menyalin binary Wine ke volume server.

Installer memasang BDS, LeviLamina, dan paket tambahan pada tahap **Installing**. World, state lip, cache, konfigurasi, dan prefix .lip/wine yang berisi runtime Visual C++ disimpan di volume server. Installer memakai pemilik volume sebagai UID/GID proses lip jika pemiliknya non-root. Jika direktori volume masih milik root, installer mengalihkan kepemilikan direktori tersebut saja ke pengguna container (1000:1000), lalu menjalankan lip sebagai pengguna itu. Wings menyesuaikan kepemilikan file saat boot jika pemeriksaan izin node aktif. Jika pemeriksaan itu dimatikan dan node memakai UID/GID lain, siapkan kepemilikan volume sesuai node sebelum Reinstall. Runtime menyetel alokasi UDP lalu menjalankan server lewat lip.

[Penyimpanan Wine dan prefix lip](https://levimc.org/lip/guides/linux_macos.html) · [Kode installer Wings](https://github.com/pterodactyl/wings/blob/develop/server/install.go)

## Build dan publish

1. Ekstrak ZIP dan masukkan seluruh isi direktori, termasuk .github, ke root repo GitHub.
2. Push ke main atau jalankan workflow **Build and publish Linux x64 image** dari main. Workflow membangun kedua image dan memeriksa installer serta startup yang dapat diedit.
3. Beri Wings akses tarik ke package GHCR dengan membuatnya publik atau mengonfigurasi kredensial registry di node.
4. Ganti kedua alamat ghcr.io/your-owner/levilamina-pterodactyl dalam egg dengan alamat package kamu. Bagian docker_images memakai tag latest dan scripts.installation.container memakai tag installer. Untuk menahan keduanya pada commit yang sama, gunakan pasangan sha-<commit> dan installer-sha-<commit>.

Build dan publish manual dengan Docker BuildKit. Ganti OWNER dengan nama akun atau organisasi huruf kecil.

```sh
image=ghcr.io/OWNER/levilamina-pterodactyl
docker build --platform linux/amd64 --target installer -t "$image:installer" .
docker build --platform linux/amd64 --target runtime -t "$image:latest" .
docker login ghcr.io
docker push "$image:installer"
docker push "$image:latest"
```

## Panel dan startup

1. Impor egg JSON, atau perbarui konfigurasi egg yang sudah diimpor termasuk **Docker Images**, **Startup Command**, serta image dan skrip di **Install Script**. Server yang sudah dibuat menyimpan image dan startup sendiri. Perbarui keduanya dari tab **Startup** admin untuk server tersebut.
2. Buat server dengan alokasi UDP utama, misalnya 19142. Biarkan **Skip Egg Install Script** kosong. Isi EULA=TRUE setelah menyetujui [Minecraft EULA](https://www.minecraft.net/eula), dan pilih VERSION sebelum **Create Server**. VERSION menerima LATEST atau versi eksplisit seperti 26.60.7.
3. Paket tambahan diatur lewat PACKAGES sebagai daftar sumber lip yang dipisahkan spasi. Administrator dapat mengisi GITHUB_MIRROR_URL dengan alamat proxy tepercaya. Image dibangun dengan akses ke unduhan Wine. Installer di node masih membutuhkan akses keluar untuk BDS, paket lip dan runtime Visual C++.
4. Tunggu tahap **Installing** selesai. Jika instalasi belum lengkap, startup bawaan meminta kamu memeriksa log instalasi atau menjalankan **Reinstall**. Stop command tetap berupa perintah konsol stop.

Startup bawaan berupa satu baris shell yang dapat diedit lewat Panel. Contoh mengganti konfigurasi debug sebelum menjalankan proses utama.

```sh
WINEDEBUG=-all; export WINEDEBUG; levi-prepare && exec lip run
```

Gunakan sintaks shell seperti $SERVER_PORT untuk variabel lingkungan. Pertahankan levi-prepare untuk menyetel alokasi Panel ke server-port dan exec pada program terakhir untuk meneruskan sinyal stop. Port IPv6 internal memakai 19133, atau 19132 saat alokasi utama 19133. Pengaturan game lainnya ada di server.properties.

## Server yang sudah ada

Cadangkan volume sebelum mengganti image. Reinstall menjalankan skrip installer terhadap volume yang sama. Jika .lip/state.json dan bedrock_server_mod.exe sudah ada, skrip mempertahankan instalasi; pengaturan VERSION dan PACKAGES hanya berlaku pada pemasangan awal. Untuk volume lama dengan tooth_lock.json, skrip mencoba jalur migrasi LiteLDev. Coba migrasi pada salinan volume terlebih dulu.

Jika versi sebelumnya menaruh binary Wine di .local/share/lip/wine, versi baru menggunakan salinan yang ada di image. Setelah backup dan uji boot berhasil, salinan lama di volume dapat dibersihkan saat server berhenti. Pertahankan .lip/wine karena itu prefix per server.

## Uji dari Docker

Gunakan host Linux x86_64 dengan Docker. Siapkan kedua image lokal sesuai perintah build di atas. Ganti OWNER dan set EULA=TRUE hanya setelah kamu menyetujui EULA.

```sh
image=ghcr.io/OWNER/levilamina-pterodactyl
data_dir=$(mktemp -d)
sudo chown 988:988 "$data_dir"
docker run --rm -v "$data_dir:/mnt/server" -e EULA=TRUE -e VERSION=26.60.7 \
  "$image:installer" sh -ec 'exec levi-install'
docker run --name levi-smoke -it --read-only --tmpfs /tmp:rw,exec,size=100m \
  --user 988:988 -v "$data_dir:/home/container" -p 19142:19142/udp \
  -e SERVER_PORT=19142 -e 'STARTUP=levi-prepare && exec lip run' "$image:latest"
```

Tunggu **Server started**, hubungkan klien Bedrock, kirim perintah list dan stop, lalu restart untuk memeriksa world. Periksa juga bahwa prefix .lip/wine terbentuk dan volume baru tidak memuat binary Wine. Build image dan integrasi runtime serta Wings belum dijalankan di sesi ini.
