typedef struct tor_main_configuration_t tor_main_configuration_t;
tor_main_configuration_t *tor_main_configuration_new(void) { return 0; }
int tor_main_configuration_set_command_line(tor_main_configuration_t *cfg,
                                            int argc, char *argv[]) {
    (void)cfg; (void)argc; (void)argv;
    return -1;
}
void tor_main_configuration_free(tor_main_configuration_t *cfg) { (void)cfg; }
int tor_run_main(const tor_main_configuration_t *cfg) {
    (void)cfg;
    return -1;
}
const char *tor_api_get_provider_version(void) { return "0"; }
