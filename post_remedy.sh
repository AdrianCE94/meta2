#!/bin/bash
#####################################################################
# Script de Verificación Post-Remediación
# Proyecto: Vulnerability Assessment Metasploitable 2
# Autor: Adrian CE - IES Alixar
# Fecha: 2025-11-26
#####################################################################

echo "╔══════════════════════════════════════════════════════════════╗"
echo "║  VERIFICACIÓN POST-REMEDIACIÓN - METASPLOITABLE 2           ║"
echo "╚══════════════════════════════════════════════════════════════╝"
echo ""

TARGET="172.22.0.108"  # Cambiar por IP real
PASSED=0
FAILED=0

# Colores
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

##########################
# 1. SERVICIOS CRÍTICOS
##########################
echo "[1] 🔍 Verificando servicios vulnerables críticos..."
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

for service in vsftpd distcc unrealircd; do
    if systemctl is-active --quiet $service 2>/dev/null; then
        echo -e "   ${RED}❌ CRÍTICO${NC}: $service TODAVÍA ACTIVO"
        ((FAILED++))
    else
        echo -e "   ${GREEN}✅${NC} $service: detenido"
        ((PASSED++))
    fi
done

##########################
# 2. PUERTOS CRÍTICOS
##########################
echo ""
echo "[2] 🔓 Verificando puertos críticos expuestos..."
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

CRITICAL_PORTS="21 512 513 3632 6200 6667 6697 1524"

for port in $CRITICAL_PORTS; do
    if ss -tuln | grep -q ":$port "; then
        echo -e "   ${RED}❌ CRÍTICO${NC}: Puerto $port TODAVÍA ABIERTO"
        ((FAILED++))
    else
        echo -e "   ${GREEN}✅${NC} Puerto $port: cerrado"
        ((PASSED++))
    fi
done

##########################
# 3. SSH HARDENING
##########################
echo ""
echo "[3] 🔐 Verificando configuración SSH..."
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

if grep -q "^PermitRootLogin no" /etc/ssh/sshd_config 2>/dev/null; then
    echo -e "   ${GREEN}✅${NC} PermitRootLogin: deshabilitado"
    ((PASSED++))
else
    echo -e "   ${RED}❌ ALTO${NC}: Root login TODAVÍA HABILITADO"
    ((FAILED++))
fi

if grep -q "^PasswordAuthentication no" /etc/ssh/sshd_config 2>/dev/null; then
    echo -e "   ${GREEN}✅${NC} PasswordAuthentication: deshabilitado"
    ((PASSED++))
else
    echo -e "   ${YELLOW}⚠️  MEDIO${NC}: Autenticación por contraseña habilitada"
fi

##########################
# 4. CREDENCIALES POR DEFECTO
##########################
echo ""
echo "[4] 🔑 Verificando credenciales por defecto..."
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

# MySQL root password
if mysql -u root -e "SELECT 1" 2>/dev/null; then
    echo -e "   ${RED}❌ CRÍTICO${NC}: MySQL root SIN PASSWORD"
    ((FAILED++))
else
    echo -e "   ${GREEN}✅${NC} MySQL root: password configurado"
    ((PASSED++))
fi

##########################
# 5. FIREWALL
##########################
echo ""
echo "[5] 🛡️  Verificando configuración firewall..."
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

if command -v iptables &> /dev/null; then
    if sudo iptables -L INPUT | grep -q "DROP"; then
        echo -e "   ${GREEN}✅${NC} Firewall: políticas restrictivas detectadas"
        ((PASSED++))
    else
        echo -e "   ${YELLOW}⚠️  MEDIO${NC}: Firewall sin políticas DROP"
    fi
fi

##########################
# 6. NMAP RE-SCAN
##########################
echo ""
echo "[6] 🔎 Re-escaneando puertos críticos..."
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

if command -v nmap &> /dev/null; then
    OPEN_CRITICAL=$(nmap -p 21,3632,6667,6200,512,513,1524 $TARGET 2>/dev/null | grep "open" | wc -l)
    
    if [ $OPEN_CRITICAL -eq 0 ]; then
        echo -e "   ${GREEN}✅${NC} Puertos críticos: todos cerrados"
        ((PASSED++))
    else
        echo -e "   ${RED}❌ CRÍTICO${NC}: $OPEN_CRITICAL puertos críticos TODAVÍA ABIERTOS"
        nmap -p 21,3632,6667,6200,512,513,1524 $TARGET 2>/dev/null | grep "open"
        ((FAILED++))
    fi
else
    echo -e "   ${YELLOW}⚠️${NC} Nmap no instalado, salteando re-scan"
fi

##########################
# 7. VERSIONES DE SOFTWARE
##########################
echo ""
echo "[7] 📦 Verificando versiones de software..."
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

# Apache
if command -v apache2 &> /dev/null; then
    APACHE_VER=$(apache2 -v 2>/dev/null | grep "Server version" | awk '{print $3}')
    echo "   Apache: $APACHE_VER"
fi

# MySQL
if command -v mysql &> /dev/null; then
    MYSQL_VER=$(mysql --version 2>/dev/null | awk '{print $5}')
    echo "   MySQL: $MYSQL_VER"
fi

# SSH
if command -v ssh &> /dev/null; then
    SSH_VER=$(ssh -V 2>&1 | awk '{print $1}')
    echo "   SSH: $SSH_VER"
fi

##########################
# RESUMEN
##########################
echo ""
echo "╔══════════════════════════════════════════════════════════════╗"
echo "║                    RESUMEN DE VERIFICACIÓN                    ║"
echo "╚══════════════════════════════════════════════════════════════╝"
echo ""
echo -e "   ${GREEN}✅ Tests pasados:${NC} $PASSED"
echo -e "   ${RED}❌ Tests fallidos:${NC} $FAILED"
echo ""

TOTAL=$((PASSED + FAILED))
if [ $TOTAL -gt 0 ]; then
    SCORE=$((PASSED * 100 / TOTAL))
    echo "   📊 Score de Seguridad: $SCORE%"
    echo ""
    
    if [ $SCORE -ge 90 ]; then
        echo -e "   ${GREEN}🎉 Sistema en buen estado de seguridad${NC}"
    elif [ $SCORE -ge 70 ]; then
        echo -e "   ${YELLOW}⚠️  Mejorar configuraciones pendientes${NC}"
    else
        echo -e "   ${RED}🚨 SISTEMA VULNERABLE - Remediación urgente requerida${NC}"
    fi
fi

echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S')"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"