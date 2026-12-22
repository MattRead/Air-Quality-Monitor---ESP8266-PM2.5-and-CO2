# ESP8266 Air Quality Monitor (SCD41 + DC01 PM2.5)

An ESPHome-based indoor air quality monitor powered by an **ESP8266** (Wemos D1 Mini or NodeMCU), combining a **Sensirion SCD41** (true NDIR CO₂, temperature, and humidity) with a **DC01 PM2.5** fanless optical dust sensor.

## Features

- **CO₂ Monitoring:** True NDIR carbon dioxide sensing (ppm) via the SCD41 over I²C.
- **Temperature & Humidity:** Integrated ambient temperature and relative humidity from the SCD41.
- **PM2.5 Monitoring:** Silent, fanless optical dust sensing (µg/m³) via the DC01 over software UART (`9600` baud).
- **Human-Readable Air Quality Rating:** Template text sensor mapping CO₂ levels to *Excellent*, *Good*, *Moderate*, *Poor*, or *Unhealthy*.
- **Home Assistant Ready:** Seamless native ESPHome API integration with `throttle_average` smoothing to reduce database spam.

## Hardware Required

- **Microcontroller:** ESP8266 board (e.g., Wemos D1 Mini or NodeMCU v2)
- **CO₂ / Temp / Humidity Sensor:** Sensirion SCD41 (I²C, address `0x62`)
- **PM2.5 Sensor:** DC01 Infrared Optical Dust Sensor with 4-pin ZH1.5mm UART cable
- **Power Supply:** 5V Micro-USB / USB-C supply (needed to power the DC01 via `5V`/`VIN`)

## Wiring

```text
Component             Sensor Pin       Wire Color (Typical)   ESP8266 Pin         NodeMCU / D1 Mini
-----------------------------------------------------------------------------------------------------
SCD41 (I2C)           VDD (or VCC)     Red                    3.3V                3V3
SCD41 (I2C)           GND              Black                  GND                 G / GND
SCD41 (I2C)           SCL              Yellow / White         GPIO5               D1
SCD41 (I2C)           SDA              Green / Blue           GPIO4               D2
DC01 PM2.5 (UART)     VCC              Red                    5V (or VIN / VU)    5V / VIN
DC01 PM2.5 (UART)     GND              Black                  GND                 G / GND
DC01 PM2.5 (UART)     TX               Yellow / Green         GPIO14              D5
DC01 PM2.5 (UART)     RX               Blue / White           Leave unconnected   -
```

### Wiring Notes
- **Voltage Warning:** Connect the **SCD41** to **`3.3V`** and the **DC01** to **`5V` / `VIN`**.
- **Shared Ground:** Ensure both sensors share a common **`GND`** with the ESP8266.
- **No External Fan Required:** The DC01 is a fanless sensor that relies on natural thermal convection.

## ESPHome Configuration

Copy the YAML below into your ESPHome dashboard or local config directory. Make sure your `secrets.yaml` defines `wifi_ssid`, `wifi_password`, `api_encryption_key`, and `ota_password`.

```yaml
esphome:
  name: air-quality-monitor
  friendly_name: Air Quality Monitor

esp8266:
  board: d1_mini # Change to 'nodemcuv2' if using a NodeMCU

logger:

api:
  encryption:
    key: !secret api_encryption_key

ota:
  - platform: esphome
    password: !secret ota_password

wifi:
  ssid: !secret wifi_ssid
  password: !secret wifi_password

# I2C Bus for SCD41
i2c:
  sda: GPIO4 # D2
  scl: GPIO5 # D1
  scan: true

# UART Bus for DC01 PM2.5 Sensor
uart:
  id: dc01_uart
  rx_pin: GPIO14 # D5 (connect to DC01 TX)
  baud_rate: 9600
  data_bits: 8
  parity: NONE
  stop_bits: 1

# Poll and parse the 4-byte DC01 frame: [0xA5, DATAH, DATAL, SUM]
interval:
  - interval: 1s
    then:
      - lambda: |-
          while (id(dc01_uart).available() >= 4) {
            uint8_t header = id(dc01_uart).read();
            if (header == 0xA5) {
              uint8_t data_h = id(dc01_uart).read();
              uint8_t data_l = id(dc01_uart).read();
              uint8_t checksum = id(dc01_uart).read();
              uint8_t calc_sum = (header + data_h + data_l) & 0xFF;
              if (calc_sum == checksum) {
                uint16_t pm25 = (data_h * 128) + data_l;
                id(dc01_pm25).publish_state(pm25);
              }
            }
          }

sensor:
  # 1. SCD41 CO2, Temperature & Humidity Sensor
  - platform: scd4x
    address: 0x62
    co2:
      name: "CO2"
      id: scd41_co2
    temperature:
      name: "Temperature"
      id: scd41_temp
    humidity:
      name: "Humidity"
      id: scd41_hum
    measurement_mode: periodic
    automatic_self_calibration: true
    update_interval: 60s

  # 2. DC01 PM2.5 Sensor (updated via the UART interval lambda above)
  - platform: template
    name: "PM2.5"
    id: dc01_pm25
    unit_of_measurement: "µg/m³"
    icon: "mdi:blur"
    device_class: pm25
    state_class: measurement
    accuracy_decimals: 0
    filters:
      - throttle_average: 15s

# Optional: Translates real CO2 ppm levels into readable air quality status
text_sensor:
  - platform: template
    name: "Air Quality Rating"
    icon: "mdi:air-filter"
    lambda: |-
      if (isnan(id(scd41_co2).state)) {
        return {"Warming up..."};
      }
      float co2 = id(scd41_co2).state;
      if (co2 < 800) {
        return {"Excellent"};
      } else if (co2 < 1000) {
        return {"Good"};
      } else if (co2 < 1400) {
        return {"Moderate"};
      } else if (co2 < 2000) {
        return {"Poor"};
      } else {
        return {"Unhealthy"};
      }
    update_interval: 60s
```

## Enclosure & Placement Tips

- **Mount the DC01 Vertically:** Position the DC01 so its air vents run top-to-bottom. Warm air from its internal heating element rises through the chamber, drawing in fresh room air naturally.
- **Keep Vents Unobstructed:** Include intake and exhaust slots in your enclosure aligned with the DC01 vents.
- **SCD41 Calibration:** `automatic_self_calibration: true` assumes the sensor is exposed to fresh outdoor air (~400–420 ppm) at least once every 7 days. If placed in a poorly ventilated space, disable ASC and run a manual forced calibration outdoors.
- **Warm-Up Time:** The SCD41 begins reporting valid CO₂ measurements within 5–10 seconds of boot.

## Troubleshooting

- **DC01 reports `unknown` or invalid values:** Confirm the DC01 is powered by `5V` (not `3.3V`) and that its `TX` wire is connected to `GPIO14` (`D5`). Temporarily enable `debug:` under `uart:` in ESPHome to verify whether your module uses the standard `0xA5` 4-byte frame format.
- **Occasional dropped UART frames:** Minor checksum drops on `GPIO14` software UART during Wi-Fi spikes are normal and safely ignored by the checksum validation.
- **SCD41 not found on I²C:** Check the ESPHome boot log (`scan: true`) and confirm address `0x62` appears. Verify `SDA` (`GPIO4`/`D2`) and `SCL` (`GPIO5`/`D1`) are not swapped.

## License

MIT

## 3D Printed Enclosure

An optional parametric OpenSCAD enclosure (`air_quality_case.scad`) is included to house the ESP8266, SCD41, and DC01 PM2.5 sensor with proper airflow and thermal separation.

### Design Highlights
* **Thermal & Airflow Separation:** The **SCD41** sits in the lower, cool compartment with side ventilation slots to stay insulated from heat rising off the ESP8266.
* **Vertical Convection Channel:** The **DC01 PM2.5** mounts vertically in its own side bay with aligned bottom intake and top exhaust slots so warm air rises naturally through its sensing chamber.
* **Snap-Fit Lid & USB Cutout:** Features a friction-fit back lid and a side cutout aligned to the ESP8266 USB port.

### Printing & Assembly Tips
* **How to Export:** Open `air_quality_case.scad` in [OpenSCAD](https://openscad.org/), press **F6** to render, and export to `.stl` for slicing. *(Set `part = "body"` or `part = "lid"` if you want to print them separately.)*
* **Filament:** **PETG** or **ABS** is recommended to handle continuous warmth from the ESP8266; **PLA** works fine at normal room temperatures.
* **Settings:** `0.2 mm` layer height, `15–20%` gyroid infill, **no supports needed** (print flat on the front face).
* **Component Placement:**
  * **SCD41:** Bottom-left compartment (double-sided foam tape or a small dab of hot glue).
  * **ESP8266:** Top-left compartment with the USB port facing the left cutout.
  * **DC01 PM2.5:** Standing vertically in the right-hand bay with vents aligned directly to the bottom intake and top exhaust slots.
