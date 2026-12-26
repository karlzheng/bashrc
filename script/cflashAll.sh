#!/bin/bash

echo "Are you sure want to erase userdata ?"
read -p "y|n" c
if [ "x${c}" == "xy" ] || [ "x${c}" == "xY" ] || [ "x${c}" == "x" ];then
	fastboot erase userdata
	fastboot erase cache
else
	echo "Cancel erase userdata! Exit!"
	exit 1
fi

function fastbootFlash()
{
	echo "fastboot flash $*"
	fastboot flash "$@"
}

function flashImage()
{
	if compgen -G "primary_gpt_*_32G" > /dev/null;then
		fastbootFlash  primary_gpt primary_gpt_*_32G
	fi
	if compgen -G "second_gpt_*_32G" > /dev/null;then
		fastbootFlash  second_gpt second_gpt_*_32G
	fi
	if compgen -G "u-boot-E5430-*.bin" > /dev/null;then
		fastbootFlash bootloader u-boot-E5430-*.bin
	else
		if [ -f u-boot.bin ];then
			fastbootFlash bootloader u-boot.bin
		fi
	fi
	if [ -f logo.bin ];then
		fastbootFlash bootlogo logo.bin
	fi
	if [ -f zImage-dtb ];then
		fastbootFlash kernel zImage-dtb
	else
		if [ -f kernel ];then
			fastbootFlash kernel kernel
		else
			if [ -f zImage ];then
				fastbootFlash kernel zImage
			fi
		fi
	fi
	if [ -f ramdisk-uboot.img ];then
		fastbootFlash ramdisk ramdisk-uboot.img
	else
		if [ -f ramdisk.img ];then
			fastbootFlash ramdisk ramdisk.img
		fi
	fi
	if [ -f ramdisk.img.ub ];then
		fastbootFlash ramdisk ramdisk.img.ub
	fi
	if [ -f system.img ];then
		fastbootFlash system system.img
	fi
}

flashImage
fastboot reboot
