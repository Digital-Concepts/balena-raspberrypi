# Do not ship the auto-applied EEPROM image. The Raspberry Pi bootloader flashes
# a file named pieeprom.upd into SPI at power-on whenever ENABLE_SELF_UPDATE is
# set in the running bootloader, before any kernel runs. Staging it means every
# first boot rewrites the bootloader.
BALENA_BOOT_PARTITION_FILES:remove = "rpi-eeprom/pieeprom.upd:/pieeprom.upd rpi-eeprom/pieeprom.sig:/pieeprom.sig"
