# Remove paths injected by the legacy, globally exposed vendor in an underlay.
# Fields2Cover embeds its solver and adds no solver paths to the environment.
for _ortools_var in PATH LD_LIBRARY_PATH CMAKE_PREFIX_PATH PKG_CONFIG_PATH; do
  eval "_ortools_set=\${${_ortools_var}+x}"
  [ "$_ortools_set" = x ] || continue
  eval "_ortools_value=\"\${${_ortools_var}-}\""
  _ortools_clean=
  _ortools_separator=
  while :; do
    case "$_ortools_value" in
      *:*)
        _ortools_entry=${_ortools_value%%:*}
        _ortools_value=${_ortools_value#*:}
        _ortools_more=1 ;;
      *)
        _ortools_entry=$_ortools_value
        _ortools_more=0 ;;
    esac
    case "$_ortools_entry" in
      */opt/ortools_vendor|*/opt/ortools_vendor/bin|*/opt/ortools_vendor/lib|*/opt/ortools_vendor/lib64|*/opt/ortools_vendor/lib/pkgconfig|*/opt/ortools_vendor/lib64/pkgconfig)
        ;;
      *)
        _ortools_clean="$_ortools_clean$_ortools_separator$_ortools_entry"
        _ortools_separator=: ;;
    esac
    [ "$_ortools_more" = 1 ] || break
  done
  export "$_ortools_var=$_ortools_clean"
done
unset _ortools_var _ortools_value _ortools_clean _ortools_separator
unset _ortools_entry _ortools_more _ortools_set
