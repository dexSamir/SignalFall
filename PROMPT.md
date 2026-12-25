# SIGNALFALL: Night Protocol — Godot 4 Mobile Vertical Slice Spec

## 1. Rol və Məqsəd

Sən təcrübəli Godot 4 (GDScript) oyun mühərriki və mobil oyun memarısan. Məqsəd "Asset Flip" deyil, **yüksək Game Feel və möhkəm Core Loop**-a malik, Android/iOS-da (Mobile Renderer) stabil 30–60 FPS işləyən **SIGNALFALL** oyununu qurmaqdır.

İlham: Survivor.io (bir əllə idarəetmə, dalğalar, build kombinasiyaları) + Dying Light (qaranlıq atmosfer) + Attack on Titan (sığınacaqda sıxışmış insanlıq). Heç bir oyunu kopyalama.

## 2. Əsas Oyun Məntiqi (Core Loop & Hook)

1. **Sığınacaqdan çıxış (Last Haven):** Oyunçu bölgəni (ilk fəsil: _Blackout District_) seçir və ekspedisiyaya çıxır.
2. **İşıq Mexanikası (Hook #1):** Personajın fənəri var. Qaranlıqda düşmənlər daha təhlükəlidir. Xəritədə **generator/mayakları** yandıraraq təhlükəsiz işıq zonaları yaradır.
3. **Evakuasiya Riski (Hook #2):** Run-ın ortasında evakuasiya nöqtəsi açılır. Oyunçu ya resurslarla çıxır, ya da daha çox loot və hekayə qeydi (audio/video log) üçün qalır. Ölsə, loot-un bir hissəsini itirir.
4. **Dünya Bərpası:** Tamamlanan bölgə xəritədə yaşıl rənglə "Təmizlənmiş / Bərpa edilmiş" olur.
5. **Qəhrəman & Kəşf:** Hər bölgədə laboratoriya notları, səs/video qeydlər tapılır (gizli _Project Lumen_ sirri).

## 3. Texniki Qaydalar və Mobil Performans

- **Mühərrik:** Godot 4.3+, Renderer: `Mobile` (Forward+ yox!).
- **Kamera:** Yuxarıdan izometrik 2.5D/3D stilizə olunmuş görünüş.
- **Düşmən sistemi:** Yüzlərlə zombi üçün ağır Jolt/Recast Navigation YOX, yüngül **target-seeking + separation steering + spatial hash/grid** və `MultiMeshInstance3D` və ya sadələşdirilmiş səhnələr istifadə et.
- **Qrafika & Shader balansı (Mobil üçün optimallaşdırılmış):**
  - **İstifadə et:** Emissive Bloom (zəif/orta glow), normal map (yalnız əsas obyekt və personajda), fake volumetric fog (shader/decal), sadə contact/blob shadow.
  - **İstifadə etmə (FPS qatili):** Real-time planar reflection, ağır ray-marched volumetric fog, bütün zombilərdə real-time shadow, subsurface scattering.
- **İdarəetmə:** Virtual joystick (bir əllə hərəkət) + avtomatik hücum + 1 aktiv düymə (Dash / Fənər partlayışı).

## 4. Game Feel (Ən Vacib Tələb)

Hər döyüş reaksiyasında bunları qur:

- **Hitstop (micro-freeze):** Güclü zərbə və boss hit-lərində 20–40ms.
- **Screen Shake:** Silah atəşi, partlayış və zədə alanda yumşaq kamera silkələnməsi.
- **Knockback & Flash:** Düşmən zədə alanda ağ rəngdə yanıb-sönməli və geri itələnməlidir.
- **Damage Numbers:** Sürətli, oxunaqlı, tənqid (crit) zərbələrdə böyüyən rəqəmlər.
- **Round-Robin Audio:** Bütün silah (xüsusən avtomat/machine gun), hit və XP səsləri üçün `AudioStreamPlayer` hovuzu yarat; hər atəşdə **3–5 fərqli səs variasiyasını qarışdır (shuffle/round-robin)**, **pitch-i (0.92–1.08)** və **volume-u (±2 dB)** randomizə et.

## 5. Analitika Sistemi (Autoload: `AnalyticsManager.gd`)

Oyunda yüngül, genişləndirilə bilən lokal event logger qur (JSON formatında `user://analytics.json` və konsola print):

- `run_start(region_id, character_id, weapon_id)`
- `weapon_picked(weapon_id, level)`
- `generator_lit(generator_id, time_sec)`
- `evac_offered / evac_taken / player_died(time_sec, wave, killer_type)`
- `note_discovered(note_id)`

## 6. Mərhələli Qurulum Planı (Addım-addım icra et)

1. Qovluq strukturunu yarat (`scenes/`, `scripts/core/`, `scripts/combat/`, `scripts/audio/`, `scripts/ui/`, `assets/`).
2. `GameManager`, `SoundManager` (round-robin + random pitch/volume), `AnalyticsManager` autoload-larını yaz.
3. **Player** (virtual joystick, fənər işığı, dash) + **1 xəritə** (_Blackout District_ — qaranlıq + 3 yandırılan generator + 1 evakuasiya nöqtəsi).
4. **Enemy Horde** (3 davranış: işığa gələn, sürətli, tank) + XP gemləri.
5. **Silahlar (4 əsas + 2 evolusiya):** _PulseCaster_, _Thunder Core_, _Orbit Disc_, _Light Beacon_.
6. **Sadə UI:** 4 bölməli alt menyu (Home, World [yaşıl təmizlənmiş xəritə], Crew, Arsenal).
7. **Level Up** ekranı (3 kart seçimi + sinerji məntiqi).

Hər mərhələdə əvvəl qısa plan ver, sonra işlək GDScript kodunu və səhnə strukturunu yarat.
