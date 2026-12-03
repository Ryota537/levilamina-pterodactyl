# LeviLamina di Pterodactyl

Image untuk node Wings Linux x86_64. Minecraft Bedrock Dedicated Server versi Windows dan LeviLamina berjalan lewat Wine yang dikelola lip. File server, world, konfigurasi lip, dan prefix Wine disimpan dalam volume Wings di /home/container.

Adaptasi mengikuti [Dockerfile upstream](https://github.com/LiteLDev/docker-levilamina-server/blob/main/wine/Dockerfile), termasuk lip 0.41.1, checksum unduhan, dan pustaka Linux. [Entrypoint upstream](https://github.com/LiteLDev/docker-levilamina-server/blob/main/wine/entrypoint.sh) memasang server saat boot pertama lalu meneruskan konsol dan proses stop melalui lip. [Compose upstream](https://github.com/LiteLDev/docker-levilamina-server/blob/main/wine/compose.yaml) memasang volume di /data dan membuka port UDP. Adaptasi ini memakai volume standar Wings, menangani UID numerik dari node, dan menyetel port setelah instalasi pertama.

## Build dan publish

1. Ekstrak paket. Masukkan seluruh isi direktori, termasuk .github, ke root repo GitHub.
2. Push ke branch main atau jalankan **Build and publish Linux x64 image** dari branch main. Workflow memeriksa sintaks dan JSON, membangun image, menjalankan pemeriksaan lip dan penolakan EULA, lalu menerbitkan tag latest dan sha-<commit> ke ghcr.io/<owner>/levilamina-pterodactyl.
3. Atur visibilitas package ke **Public** agar Wings dapat menarik image. Untuk package privat, konfigurasikan autentikasi registry di Wings. Jika package sudah ada, pastikan repo ini memiliki akses tulis.
4. Dalam egg, ganti ghcr.io/your-owner/levilamina-pterodactyl:latest dengan alamat image Anda. Gunakan tag sha-<commit> untuk menahan image pada satu revisi.

Build manual dari root repo dengan Docker dan BuildKit. Ganti OWNER dengan nama akun atau organisasi GitHub huruf kecil.

```sh
image=ghcr.io/OWNER/levilamina-pterodactyl:latest
docker build --platform linux/amd64 -t "$image" .
docker login ghcr.io
docker push "$image"
```

## Impor dan jalankan di Panel

1. Buka **Admin → Nests → Import Egg**, pilih nest Minecraft, lalu unggah egg-levilamina-wine.json yang sudah memuat alamat image Anda.
2. Buat server dengan egg itu. Pilih alokasi utama pada port UDP yang tersedia, misalnya 19132 atau 19142, dan izinkan port itu di firewall. Entrypoint menyetel server-port dari SERVER_PORT pada setiap boot dan mematikan LAN visibility. Port IPv6 internal memakai 19133, atau 19132 jika port utama 19133. Untuk koneksi Bedrock, gunakan alokasi utama.
3. Pada **Startup**, set EULA ke TRUE setelah Anda menyetujui [Minecraft EULA](https://www.minecraft.net/eula). Biarkan perintah startup /usr/local/bin/entrypoint.sh dan stop command stop.
4. Set VERSION ke LATEST atau versi eksplisit, misalnya 26.60.7. Administrator dapat mengisi PACKAGES dengan nama paket lip yang dipisahkan spasi dan GITHUB_MIRROR_URL dengan alamat proxy GitHub tepercaya. Server memerlukan akses keluar untuk mengunduh paket, Wine, Visual C++ runtime, dan BDS.
5. Setelah instalasi Panel selesai, klik **Start**. Unduhan game berlangsung pada boot pertama. Tunggu keluaran **Server started**, lalu hubungkan Minecraft Bedrock yang versinya cocok dengan BDS ke IP dan port alokasi utama.
6. Jalankan perintah list di Console, tekan **Stop**, lalu tekan **Start**. Pastikan perintah konsol dijawab, server berhenti normal, dan world tersimpan setelah restart.

VERSION dan PACKAGES berlaku untuk pemasangan awal. Untuk upgrade, buat cadangan volume, uji versi baru pada salinan, dan gunakan operasi paket lip yang sesuai. Mengosongkan GITHUB_MIRROR_URL mempertahankan konfigurasi proxy yang sudah disimpan lip.

## Pindah dari image upstream

Hentikan server dan cadangkan volume lama. Salin seluruh isi /data, termasuk file tersembunyi, worlds/, mods/, dan server.properties, ke root volume Wings sebelum start pertama. Pastikan UID/GID Wings dapat membaca dan menulis volume. Entrypoint mencoba migrasi upstream jika menemukan tooth_lock.json tanpa .lip/state.json. Uji boot pada salinan karena migrasi dan pemindahan prefix Wine belum diuji. Untuk layout lama yang berbeda, pindahkan world dan konfigurasi ke instalasi baru yang sudah sempat boot dan berhenti.

## Uji Docker pada node Linux

Perintah ini menguji UID selain UID bawaan image, volume persisten, root filesystem read-only, dan port UDP selain port default. Jalankan dengan EULA=TRUE hanya setelah Anda menyetujui EULA.

```sh
docker build --platform linux/amd64 -t levilamina-pterodactyl:test .
data_dir=$(mktemp -d)
sudo chown 988:988 "$data_dir"
docker run --name levi-smoke -it --read-only --tmpfs /tmp:rw,exec,size=100m \
  --user 988:988 --cap-drop ALL --security-opt no-new-privileges \
  --mount "type=bind,src=$data_dir,dst=/home/container" \
  -p 19142:19142/udp -e SERVER_PORT=19142 \
  -e STARTUP=/usr/local/bin/entrypoint.sh -e EULA=TRUE -e VERSION=26.60.7 \
  levilamina-pterodactyl:test
```

Tunggu **Server started**, sambungkan klien, lalu ketik list dan stop. Jalankan docker start -ai levi-smoke untuk memeriksa world dan mengonfirmasi lip melewati pemasangan awal. Setelah selesai, docker rm levi-smoke menghapus kontainer sementara. Direktori data tetap tersedia.

Build dan publikasi image, boot Wine/BDS, dan integrasi Wings belum dijalankan dalam sesi ini. Workflow akan menjalankan cek build saat repo diunggah. Gunakan tes Docker dan langkah Panel untuk memeriksa runtime dan integrasi.
