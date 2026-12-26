#!/bin/zsh
# Renders the billboard pictures in one low-priority job. products.sh <samples> <scale> <name,name,...>
cd "${0:A:h}/../.."
tools/heavy.sh blender -b --factory-startup -P tools/signs/products.py -- ${3:-tyre,coffee,paint,oil,soda,cement,radio} $1 $2 2>&1 | grep -A12 "DONE\|Error\|Traceback"
