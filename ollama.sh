#!/usr/bin/env bash

# v3 - Custom Wrapper for Ollama with Autocomplete
ollama() {
    if [[ "$1" == "--help-all" ]]; then
        echo "Custom ollama wrapper commands:"
        echo "  status          - Show comprehensive status"
        echo "  logs            - Follow service logs"
        echo "  gpu-restart     - Restart with GPU module reload"
        echo ""
        echo "Service commands:"
        echo "  service start   - Start Ollama service and WebUI"
        echo "  service stop    - Stop Ollama service and WebUI"
        echo "  service status  - Show service status"
        echo "  service restart - Restart Ollama service"
        echo ""
        echo "Open WebUI commands:"
        echo "  webui start     - Start Open WebUI container"
        echo "  webui stop      - Stop Open WebUI container"
        echo "  webui status    - Show WebUI status"
        echo "  webui restart   - Restart WebUI container"
        echo ""
        echo "All other commands are passed to the ollama binary"
        echo ""
        echo "=================================================="
        echo ""
        command ollama --help
        return 0
    fi

    if [[ ! "$1" =~ ^(status|logs|gpu-restart|service|webui)$ ]]; then
        command ollama "$@"
        return $?
    fi

    case "$1" in
        "status")
            _ollama_status
            ;;
        "logs")
            _ollama_logs
            ;;
        "gpu-restart")
            _ollama_gpu_restart
            ;;
        "service")
            shift
            _ollama_service "$@"
            ;;
        "webui")
            shift
            ollama_webui "$@"
            ;;
        *)
            echo "Usage: ollama [status|logs|gpu-restart] && [service|webui <start|stop|status|restart>]"
            return 1
            ;;
    esac
}

_ollama_service() {
    case "$1" in
        "start")
            _ollama_service_start
            ;;
        "stop")
            _ollama_service_stop
            ;;
        "status")
            _ollama_service_status
            ;;
        "restart")
            _ollama_service_restart
            ;;
        *)
            echo "Usage: ollama service [start|stop|restart|status]"
            return 1
            ;;
    esac
}

_ollama_service_start() {
    echo "Starting ollama.service..."
    if sudo systemctl start ollama.service; then
        echo "✓ ollama.service started successfully"
	sleep 2
        systemctl is-active ollama.service --quiet && echo "✓ Service is active"
    else
        echo "✗ Error starting ollama.service"
        return 1
    fi

    if ! docker ps --format '{{.Names}}' | grep -q "^open-webui$"; then
        read -p "Start Open WebUI container (y/N): " choice
        if [[ $choice == "y" || $choice == "Y" ]]; then
            _webui_start
        fi
    fi
}

_ollama_service_stop() {
    echo "Stopping ollama.service..."
    if sudo systemctl stop ollama.service; then
        echo "✓ ollama.service stopped successfully"
    else
        echo "✗ Error stopping ollama.service"
        return 1
    fi

    if docker ps --format '{{.Names}}' | grep -q "^open-webui$"; then
        _webui_stop
    fi
}

_ollama_service_status() {
    systemctl status ollama.service --no-pager -l
}

_ollama_service_restart() {
    _ollama_service_stop
    sleep 2
    _ollama_service_start
}

_ollama_status() {
    echo "=== Ollama Service Status ==="
    _ollama_service_status

    echo -e "\n=== GPU Status ==="
    if command -v nvidia-smi >/dev/null 2>&1; then
        nvidia-smi --query-gpu=name,memory.used,memory.total,utilization.gpu --format=csv,noheader
    else
        echo "nvidia-smi not available"
    fi

    echo -e "\n=== Open WebUI Status ==="
    _webui_status
}

_ollama_logs() {
    echo "Following ollama.service logs (Ctrl+C to exit)..."
    sudo journalctl -u ollama.service -f --no-pager
}

_ollama_gpu_restart() {
    echo "Performing GPU restart sequence..."

    echo "Stopping ollama.service..."
    if ! sudo systemctl stop ollama.service; then
        echo "✗ Error stopping ollama.service"
        return 1
    fi

    echo "Reloading nvidia_uvm module..."
    if sudo rmmod nvidia_uvm && sudo modprobe nvidia_uvm; then
        echo "✓ nvidia_uvm module reloaded successfully"
    else
        echo "✗ Error reloading nvidia_uvm module"
        return 1
    fi

    echo "Starting ollama.service..."
    if sudo systemctl start ollama.service; then
        echo "✓ ollama.service started successfully"
        echo "GPU status:"
        nvidia-smi --query-gpu=name,memory.used,memory.total --format=csv,noheader,nounits
    else
        echo "✗ Error starting ollama.service"
        return 1
    fi
}

###############################################################################

ollama_webui() {
    case "$1" in
        "start")
            _webui_start
            ;;
        "stop")
            _webui_stop
            ;;
        "status")
            _webui_status
            ;;
        "restart")
            _webui_restart
            ;;
        *)
            echo "Usage: ollama webui [start|stop|status|restart]"
            return 1
            ;;
    esac
}

_webui_start() {
    # Check if already running
    if docker ps --format '{{.Names}}' | grep -q "^open-webui$"; then
        echo "✓ Open WebUI container is already running"
        docker ps --filter name=open-webui --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"
        return 0
    fi

    # Check if container exists but is stopped
    if docker ps -a --format '{{.Names}}' | grep -q "^open-webui$"; then
        echo "Starting existing open-webui container..."
        if docker start open-webui; then
            echo "✓ Open WebUI container started successfully"
            echo "🌐 WebUI available at: http://localhost:8080"
        else
            echo "✗ Error starting open-webui container"
            return 1
        fi
    else
        echo "Creating new Open-WebUI Docker container..."
        if docker run -d \
            --network=host \
            -v open-webui:/app/backend/data \
            -e OLLAMA_BASE_URL=http://127.0.0.1:11434 \
            --name open-webui --restart no \
            ghcr.io/open-webui/open-webui:main; then
            echo "✓ Open WebUI container created and started successfully"
            echo "🌐 WebUI available at: http://localhost:8080"
        else
            echo "✗ Error creating open-webui container"
            return 1
        fi
    fi
}

_webui_stop() {
    if docker ps --format '{{.Names}}' | grep -q "^open-webui$"; then
        echo "Stopping open-webui container..."
        if docker stop open-webui; then
            echo "✓ Open WebUI container stopped successfully"
        else
            echo "✗ Error stopping open-webui container"
            return 1
        fi
    else
        echo "ℹ Open WebUI container is not running"
    fi
}

_webui_status() {
    if docker ps --format '{{.Names}}' | grep -q "^open-webui$"; then
        echo "✓ Open WebUI container is running"
        docker ps --filter name=open-webui --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"
        echo "🌐 WebUI available at: http://localhost:8080"
    elif docker ps -a --format '{{.Names}}' | grep -q "^open-webui$"; then
        echo "✗ Open WebUI container exists but is stopped"
        docker ps -a --filter name=open-webui --format "table {{.Names}}\t{{.Status}}\t{{.Image}}"
    else
        echo "✗ Open WebUI container does not exist"
    fi
}

_webui_restart() {
    _webui_stop
    sleep 2
    _webui_start
}

###############################################################################

_ollama_completion() {
    local cur="${COMP_WORDS[COMP_CWORD]}"
    local prev="${COMP_WORDS[COMP_CWORD-1]}"

    # Command definitions
    local custom_commands="status logs gpu-restart service webui"
    local standard_commands="serve create show run pull push stop list ps cp rm help version"
    local sub_commands="start stop status restart"

    # Position-based completion
    case $COMP_CWORD in
        1)
            # Complete main command
            COMPREPLY=($(compgen -W "$custom_commands $standard_commands" -- "$cur"))
            ;;
        2)
            # Complete first argument based on main command
            case "${COMP_WORDS[1]}" in
                "service"|"webui")
                    COMPREPLY=($(compgen -W "$sub_commands" -- "$cur"))
                    ;;
                "run"|"pull"|"show"|"stop"|"cp"|"rm"|"push")
                    _complete_ollama_models
                    ;;
                "create")
                    COMPREPLY=($(compgen -f -- "$cur"))
                    ;;
                *)
                    COMPREPLY=()
                    ;;
            esac
            ;;
        *)
            # No completion for higher positions
            COMPREPLY=()
            ;;
    esac
}

_complete_ollama_models() {
    local models=""

    if systemctl is-active ollama.service >/dev/null 2>&1; then
        models=$(timeout 2s ollama list 2>/dev/null | tail -n +2 | awk '{print $1}' | grep -v "^$" 2>/dev/null)
    fi

    if [[ -n "$models" ]]; then
        COMPREPLY=($(compgen -W "$models" -- "$cur"))
    else
        COMPREPLY=($(compgen -W "gemma3:12b" -- "$cur"))
    fi
}

# Register the completion function
complete -F _ollama_completion ollama

###############################################################################

# For and extra level of completion on flags like --verbose and --insecure
_ollama_completion_subcommands() {
    local cur="${COMP_WORDS[COMP_CWORD]}"
    local prev="${COMP_WORDS[COMP_CWORD-1]}"

    # Command definitions
    local custom_commands="start stop status gpu-restart logs webui"
    local standard_commands="serve create show run pull push list ps cp rm help version"
    local sub_commands="start stop status restart"

    # Model-related options for various commands
    local run_options="-v --verbose --insecure --nowordwrap --format"
    local show_options="--license --modelfile --parameters --template --system"

    case $COMP_CWORD in
        1)
            # First argument - complete with all available commands
            local all_commands="$custom_commands $standard_commands"
            COMPREPLY=($(compgen -W "$all_commands" -- "$cur"))
            ;;
        2)
            case "${COMP_WORDS[1]}" in
                "service"|"webui")
                    # Complete service subcommands
                    COMPREPLY=($(compgen -W "$sub_commands" -- "$cur"))
                    ;;
                "run"|"pull"|"show"|"stop"|"cp"|"rm"|"push")
                    # Complete with available models
                    _complete_ollama_models
                    ;;
                "create")
                    # Complete with filenames for Modelfile
                    COMPREPLY=($(compgen -f -- "$cur"))
                    ;;
                *)
                    # For custom commands, no further completion needed
                    if [[ " $custom_commands " =~ " ${COMP_WORDS[1]} " ]]; then
                        COMPREPLY=()
                    else
                        # For other standard commands, try default completion
                        _complete_ollama_models
                    fi
                    ;;
            esac
            ;;
        3)
            case "${COMP_WORDS[1]}" in
                "run")
                    # After model name, complete with run options
                    if [[ "$cur" == -* ]]; then
                        COMPREPLY=($(compgen -W "$run_options" -- "$cur"))
                    fi
                    ;;
                "show")
                    # After model name, complete with show options
                    if [[ "$cur" == -* ]]; then
                        COMPREPLY=($(compgen -W "$show_options" -- "$cur"))
                    fi
                    ;;
                "cp")
                    # Second model name for copy operation
                    _complete_ollama_models
                    ;;
            esac
            ;;
        *)
            # For higher argument positions, provide minimal completion
            COMPREPLY=()
            ;;
    esac
}

# Register the completion function
# complete -F _ollama_completion_subcommands ollama

