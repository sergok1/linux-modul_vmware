#!/bin/bash

# Остановка VMware
echo "Останавливаем VMware..."
sudo systemctl stop vmware 2>/dev/null
sudo killall -9 vmware vmware-vmx 2>/dev/null

# Удаление старых модулей
echo "Удаляем старые модули..."
sudo modprobe -r vmmon vmnet 2>/dev/null
sudo rm -f /lib/modules/$(uname -r)/misc/vmmon.ko
sudo rm -f /lib/modules/$(uname -r)/misc/vmnet.ko

# Пересборка модулей
echo "Пересобираем модули..."
sudo vmware-modconfig --console --install-all

# Поиск новых модулей
echo "Ищем скомпилированные модули..."
VMMON_PATH=$(sudo find /lib/modules/$(uname -r) -name "vmmon.ko" 2>/dev/null | head -1)
VMNET_PATH=$(sudo find /lib/modules/$(uname -r) -name "vmnet.ko" 2>/dev/null | head -1)

if [ -z "$VMMON_PATH" ] || [ -z "$VMNET_PATH" ]; then
    echo "Модули не найдены! Проверяем временные директории..."
    VMMON_PATH=$(sudo find /tmp -name "vmmon.ko" 2>/dev/null | head -1)
    VMNET_PATH=$(sudo find /tmp -name "vmnet.ko" 2>/dev/null | head -1)

    if [ -n "$VMMON_PATH" ] && [ -n "$VMNET_PATH" ]; then
        echo "Копируем модули в системную директорию..."
        sudo mkdir -p /lib/modules/$(uname -r)/misc/
        sudo cp "$VMMON_PATH" /lib/modules/$(uname -r)/misc/
        sudo cp "$VMNET_PATH" /lib/modules/$(uname -r)/misc/
        VMMON_PATH="/lib/modules/$(uname -r)/misc/vmmon.ko"
        VMNET_PATH="/lib/modules/$(uname -r)/misc/vmnet.ko"
    fi
fi

# Подпись модулей
if [ -n "$VMMON_PATH" ] && [ -n "$VMNET_PATH" ]; then
    echo "Подписываем модули..."
    sudo /usr/src/linux-headers-$(uname -r)/scripts/sign-file sha256 \
        /var/lib/shim-signed/mok/MOK.priv \
        /var/lib/shim-signed/mok/MOK.der \
        "$VMMON_PATH"

    sudo /usr/src/linux-headers-$(uname -r)/scripts/sign-file sha256 \
        /var/lib/shim-signed/mok/MOK.priv \
        /var/lib/shim-signed/mok/MOK.der \
        "$VMNET_PATH"

    # Обновление базы модулей и загрузка
    echo "Загружаем модули..."
    sudo depmod -a
    sudo modprobe vmmon
    sudo modprobe vmnet

    # Проверка
    echo "Проверяем загрузку модулей..."
    lsmod | grep -E "vmmon|vmnet"

    # Запуск VMware
    echo "Запускаем VMware..."
    sudo systemctl start vmware
else
    echo "ОШИБКА: Модули не найдены!"
fi
