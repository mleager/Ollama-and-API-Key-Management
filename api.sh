#!/bin/bash

# v2 - Auto-Discovery API Key Management with Ansible Vault
# Dynamically discovers services from encrypted *_API_KEY variables

# Location of the encrypted API_KEY variables file
FILE="LOCATION_OF_ENCRYPTED_FILE"

# Global variables to hold dynamically loaded data
declare -a SERVICES=()
declare -A API_KEYS=()

# Auto-discovery approach - loads services and keys from encrypted file
decrypt_and_source_keys() {
    local temp_file=$(mktemp)

    # Ensure cleanup on exit
    trap "rm -f '$temp_file'" EXIT

    # Decrypt to temporary file
    if ! ansible-vault view "$FILE" > "$temp_file" 2>/dev/null; then
        echo "❌ Failed to decrypt $FILE"
        rm -f "$temp_file"
        return 1
    fi

    # Clear existing arrays
    SERVICES=()
    API_KEYS=()

    # Load all API_KEY variables and auto-discover services
    while IFS= read -r line; do
        # Skip empty lines and comments
        [[ -z "$line" || "$line" =~ ^[[:space:]]*# ]] && continue

        # Match SERVICENAME_API_KEY pattern
        if [[ "$line" =~ ^(([A-Z0-9_]+)_API_KEY)=(.*)$ ]]; then
            local var_name="${BASH_REMATCH[1]}"
            local service_name="${BASH_REMATCH[2]}"
            local var_value="${BASH_REMATCH[3]}"

            # Remove quotes if present
            var_value=$(echo "$var_value" | sed 's/^"//;s/"$//')

            # Only add if the key has a value
            if [[ -n "$var_value" ]]; then
                # Dynamically declare the variable in current script
                declare -g "$var_name"="$var_value"

                # Store in associative array for easier access
                API_KEYS["$service_name"]="$var_value"

                # Add to services array
                SERVICES+=("$service_name")

                echo "🔑 Loaded $service_name API key"
            else
                echo "⚠️  Skipping $service_name (empty value)"
            fi
        fi
    done < "$temp_file"

    # Cleanup
    rm -f "$temp_file"

    if [[ ${#SERVICES[@]} -eq 0 ]]; then
        echo "❌ No valid API keys found in encrypted file"
        return 1
    fi

    echo "✅ Auto-discovered and loaded ${#SERVICES[@]} service(s): ${SERVICES[*]}"
    return 0
}

# Load keys from encrypted file
get_keys_from_file() {
    if [[ ! -f "$FILE" ]]; then
        echo "❌ Encrypted key file $FILE not found"
        return 1
    fi

    echo "🔓 Loading services and API keys from encrypted file..."
    decrypt_and_source_keys
}

# Universal expose function with lazy loading
expose_api_keys() {
    local services=("$@")
    local exposed_count=0

    # Lazy load if not already loaded
    if [[ ${#SERVICES[@]} -eq 0 ]]; then
        echo "🔄 Loading services from encrypted file..."
        get_keys_from_file || return 1
    fi

    # If no arguments, expose all discovered services
    if [[ $# -eq 0 ]]; then
        services=("${SERVICES[@]}")
    fi

    for service in "${services[@]}"; do
        # Convert to uppercase for consistency
        service=$(echo "$service" | tr '[:lower:]' '[:upper:]')

        local api_var="${service}_API_KEY"

        # Use indirect variable expansion to get the API key value
        if [[ -n "${!api_var}" ]]; then
            export "$api_var"="${!api_var}"
            echo "🔓 $service API key exposed"
            ((exposed_count++))
        else
            echo "❌ $api_var not found"
        fi
    done

    if [[ $exposed_count -gt 0 ]]; then
        echo "✅ Total: $exposed_count API key(s) exposed"
    fi
}

# Universal hide function with lazy loading
hide_api_keys() {
    local services=("$@")
    local hidden_count=0

    # Lazy load if not already loaded
    if [[ ${#SERVICES[@]} -eq 0 ]]; then
        echo "🔄 Loading services from encrypted file..."
        get_keys_from_file || return 1
    fi

    # If no arguments, hide all discovered services
    if [[ $# -eq 0 ]]; then
        services=("${SERVICES[@]}")
    fi

    for service in "${services[@]}"; do
        service=$(echo "$service" | tr '[:lower:]' '[:upper:]')
        local api_var="${service}_API_KEY"

        if [[ -n "${!api_var}" ]]; then
            unset "$api_var"
            echo "🔒 $service API key hidden"
            ((hidden_count++))
        fi
    done

    if [[ $hidden_count -gt 0 ]]; then
        echo "✅ Total: $hidden_count API key(s) hidden"
    else
        echo "ℹ️  No exposed keys to hide"
    fi
}

# Simple status check with lazy loading
check_api_keys() {
    local exposed=()
    local hidden=()

    # Lazy load if not already loaded
    if [[ ${#SERVICES[@]} -eq 0 ]]; then
        echo "🔄 Loading services from encrypted file..."
        get_keys_from_file || return 1
    fi

    for service in "${SERVICES[@]}"; do
        local api_var="${service}_API_KEY"
        if [[ -n "${!api_var}" ]]; then
            exposed+=("$service")
        else
            hidden+=("$service")
        fi
    done

    if [[ ${#exposed[@]} -gt 0 ]]; then
        echo "🔓 Exposed (${#exposed[@]}): ${exposed[*]}"
    fi

    if [[ ${#hidden[@]} -gt 0 ]]; then
        echo "🔒 Hidden (${#hidden[@]}): ${hidden[*]}"
    fi
}

# Show all available services with lazy loading
show_all_api_keys() {
    # Lazy load if not already loaded
    if [[ ${#SERVICES[@]} -eq 0 ]]; then
        echo "🔄 Loading services from encrypted file..."
        get_keys_from_file || return 1
    fi

    echo "📋 Available services:"
    for service in "${SERVICES[@]}"; do
        local api_var="${service}_API_KEY"
        if [[ -n "${!api_var}" ]]; then
            echo "  ✅ $service (configured)"
        else
            echo "  ❌ $service (not configured)"
        fi
    done
}

# Auto-completion function with dynamic service loading
_api_keys_completion() {
    local cur="${COMP_WORDS[COMP_CWORD]}"
    local services_lower=()

    # Load services if not already loaded (silent for completion)
    if [[ ${#SERVICES[@]} -eq 0 ]]; then
        get_keys_from_file &>/dev/null
    fi

    # Convert services to lowercase for completion
    for service in "${SERVICES[@]}"; do
        services_lower+=($(echo "$service" | tr '[:upper:]' '[:lower:]'))
    done

    COMPREPLY=($(compgen -W "${services_lower[*]}" -- "$cur"))
}

# Register completion functions
complete -F _api_keys_completion expose_api_keys
complete -F _api_keys_completion hide_api_keys

# Optional: Add a reload function to refresh from encrypted file
reload_api_keys() {
    echo "🔄 Reloading API keys from encrypted file..."
    SERVICES=()
    API_KEYS=()
    get_keys_from_file
}

# Optional: Add a function to show current loaded state
show_loaded_state() {
    if [[ ${#SERVICES[@]} -eq 0 ]]; then
        echo "📭 No services loaded. Run any function to auto-load from encrypted file."
    else
        echo "📦 Currently loaded services (${#SERVICES[@]}): ${SERVICES[*]}"
        echo "🔑 API keys in memory: ${#API_KEYS[@]}"
    fi
}

# Optional: Debug function to show what variables are actually set
debug_api_keys() {
    echo "🔍 Debug: Current API key variables in environment:"
    for service in "${SERVICES[@]}"; do
        local api_var="${service}_API_KEY"
        if [[ -n "${!api_var}" ]]; then
            echo "  ✅ $api_var is set"
        else
            echo "  ❌ $api_var is not set"
        fi
    done
}

