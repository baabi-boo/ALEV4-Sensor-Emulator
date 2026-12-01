"""Phase 5's independently frozen preserved numerical report inventories.

These literals were reviewed against the Phase 1--3 suite entrypoints and the
clean e0deb1c entry reports. Acceptance never obtains expected identities,
counts or group names from the candidate source or the report being checked.
Earlier-phase readers retain their historical behavior; this stricter contract
belongs only to Phase 5 acceptance.

Phase 1 retains string names rather than per-group pass records. RAW I/O calls
that list ``names``; ISET has only an aggregate count/status and its existing
comparison evidence. Preserve those schemas without inventing group records.
"""


# report field: (suite identity, exact count, ordered group names)
PHASE3_SUITES = {
    "geometry": ("phase3_geometry", 12, tuple("""
        hand_calculated_centres_edges_and_extents
        all_full_cfa_patterns_and_crop_parities
        singleton_odd_and_last_pixel_boundary_grids
        numeric_representation_normalization
        invalid_geometry_and_metadata_rejection
        unsupported_numeric_range_rejection
        readout_binding_preserves_nonspatial_configuration
        binding_conflicts_and_explicit_mode_rejection
        noisy_full_grid_single_and_dual_identity
        nonuniform_crop_matches_independent_spectral_oracle
        published_geometry_and_rounding_consistency
        rng_and_caller_state_preserved_on_success_and_failure
    """.split())),
    "geometry_edges": ("phase3_geometry_edges", 10, tuple("""
        numeric_representations_are_canonical
        bounded_descriptors_without_large_allocation
        malformed_geometry_and_numeric_range_reject
        source_identifiers_are_unambiguous
        geometry_binding_preserves_nonspatial_settings
        each_single_and_dual_binding_conflict_rejects
        complete_readout_and_explicit_binding_mode_required
        large_binding_descriptors_preserve_parity_and_strict_readouts
        spatial_output_limit_precedes_optics_for_validated_bands
        success_and_failure_consume_no_randomness
    """.split())),
    "sampling": ("phase3_sampling", 13, tuple("""
        nonuniform_crop_matches_hand_integrals
        same_extent_conserves_each_spectral_integral
        noninteger_ratio_and_subpixel_offset
        constant_linearity_and_spectral_independence
        deterministic_scalar_overlap_matrix
        source_edge_refinement_has_analytical_error_bound
        full_footprint_coverage_is_strict
        spatial_grid_validation_and_numeric_representation
        irradiance_validation_singletons_and_sparse_input
        collection_factors_are_applied_exactly_once
        aligned_crop_and_seeded_readout_identity
        numeric_underflow_and_diagnostic_limits_are_explicit
        deterministic_sampling_preserves_rng_and_caller_inputs
    """.split())),
    "optics": ("phase3_optics", 15, tuple("""
        configuration_normalization_and_stable_coefficients
        exact_identity_and_seeded_single_dual_readouts
        scalar_convolution_even_asymmetric_origins_and_physical_crops
        impulse_orientation_translation_and_complete_support_mass
        finite_crop_energy_loss_and_declared_zero_border_support
        exact_per_wavelength_kernel_mapping
        flat_field_preservation_and_linearity
        independent_complex_two_dimensional_dft
        binomial_cosine_dc_and_nyquist_oracles
        origin_phase_and_separate_continuous_aperture_reference
        cell_average_sinusoid_through_optics_sampling_and_charge
        edge_blur_before_cfa_and_collection_factors_once
        malformed_kernel_frequency_and_metadata_rejection
        uniform_grid_support_and_numeric_range_rejection
        caller_rng_and_inputs_preserved_on_success_and_failure
    """.split())),
    "integration": ("phase3_integration", 12, tuple("""
        scalar_optical_overlap_spectral_and_adc_oracle
        default_identity_matches_existing_seeded_single_and_dual
        one_shared_charge_and_equal_single_dual_expectations
        explicit_derive_and_strict_geometry_binding
        pre_psf_post_optics_equivalence_and_operation_order
        post_optics_double_blur_and_invalid_empty_psf_rejection
        exact_wavelength_kernel_association_and_plane_count
        cropped_full_grid_cfa_controls_spectral_integration
        area_fill_exposure_and_spectral_width_applied_once
        spectral_blur_precedes_cfa_wrong_model_control
        malformed_options_inputs_and_configuration_rejection
        rng_and_caller_state_on_success_and_early_late_failures
    """.split())),
    "spatial_io": ("phase3_artifacts", 28, tuple("""
        single_dual_pre_psf_post_optics_multibin_roundtrips
        singleton_rows_columns_pixels_and_single_bin_qe_shapes
        asymmetric_even_per_bin_psf_bytes_and_scalar_convolution
        independent_plane_major_little_endian_bytes_and_sha256
        independent_expected_charge_adc_clipping_flags_and_observed_merge
        original_17_digit_tokens_realmin_subnormal_and_signed_zero
        seven_times_six_micrometre_exact_coverage_and_one_ulp_gap
        tiny_positive_payloads_cannot_be_replaced_by_zero
        strict_json_grammar_duplicates_escapes_controls_and_bounds
        original_json_scalar_vector_matrix_and_nested_description_types
        escaped_nul_unicode_and_frozen_portable_identifier_contract
        keyed_source_operation_lists_preserve_order_and_reject_ambiguity
        producer_rejects_mutated_retained_results_before_publication
        missing_truncated_extra_bytes_and_stale_hashes_rejected
        updated_sha256_cannot_hide_spatial_or_readout_corruption
        exact_shapes_units_types_names_hashes_and_descriptor_fields
        complete_configuration_and_foreign_metadata_fields_required
        crop_cfa_stage_psf_halo_and_spectral_association
        outer_nested_seed_exposure_runtime_and_provenance_association
        legacy_single_and_dual_nested_manifests_use_strict_json
        hardlink_aliases_payload_directory_and_dangling_symlinks
        exact_inventory_rejects_extra_files_directories_and_dangling_links
        all_existing_target_kinds_preserved_without_overwrite
        late_publish_failure_and_racing_nesting_remove_only_owned_staging
        seeded_noisy_repeats_have_equal_bytes_and_distinct_file_identities
        caller_rng_restored_on_export_read_success_and_failure
        manifest_hash_and_payload_read_close_failures_are_reported
        staging_collisions_preserve_existing_paths_and_ambiguous_creation
    """.split())),
    "numerical_edges": ("phase3_numerical_edges", 17, tuple("""
        translated_origin_footprint_distortion_rejected
        weighted_subnormal_sampling_rejected
        weighted_subnormal_optics_rejected
        exact_copy_preserves_subnormal_values
        finite_extreme_constant_convex_averages
        unrepresentable_physical_areas_rejected
        spatial_numeric_tokens_preserve_binary64
        late_spectral_failure_restores_rng
        weighted_output_threshold_and_positive_support
        representable_and_underflowed_overlap_weights
        nonuniform_axis_area_extrema_are_checked
        point_reconstruction_extreme_contrast_is_explicit
        point_reconstruction_fraction_underflow_is_explicit
        point_reconstruction_corner_product_underflow_is_explicit
        extreme_mtf_scales_preserve_analytical_phase
        continuous_aperture_phase_limits_are_explicit
        spatial_wrapper_range_failures_restore_rng
    """.split())),
    "demo_contract": ("phase3_demo", 14, tuple("""
        core_only_summary_cannot_claim_complete_demo_or_phase
        seven_fixed_names_seeds_exposure_and_complete_configurations
        exact_file_inventory_lengths_order_and_native_readback
        summary_statistics_reconstructed_from_actual_expected_bytes
        identity_and_binomial_flat_independent_charge_and_adc
        asymmetric_shifted_impulse_location_orientation_and_mass
        edge_transition_and_cell_average_sinusoid_attenuation
        cropped_absolute_bayer_phase_and_spectral_charge
        noisy_dual_fixture_observable_merge_flags_and_charge_constraints
        same_process_repeat_independent_of_caller_rng
        existing_files_directories_and_complete_outputs_never_overwritten
        malformed_output_paths_and_include_flags_rejected
        late_required_iset_failure_refuses_completion_marker
        caller_rng_path_directory_handles_and_iset_state_restored
    """.split())),
    "iset_spatial": ("phase3_iset", 14, tuple("""
        bilinear_polynomial_multiband_cell_average_oracle
        cropped_bilinear_integral_and_knot_partition
        point_grid_malformed_coverage_and_knot_rejection
        point_conversion_numeric_scale_and_rng_isolation
        genuine_uniform_scene_optics_and_native_sensor
        genuine_ramp_scene_optics_and_native_sensor
        genuine_checker_scene_optics_and_native_sensor
        genuine_edge_scene_optics_and_native_sensor
        nonuniform_coarse_controls_and_two_refinement_sequences
        physical_binding_spectral_units_and_no_second_optics
        existing_session_preferences_rng_success_and_failure
        absent_session_preferences_restored_on_success_and_failure
        unsupported_arguments_and_missing_dependency_fail_explicitly
        exposure_linearity_and_seeded_repeatability
    """.split())),
}

PHASE2_SUITES = {
    "core": ("phase2_core", 9, tuple("""
        analytic_path_transfer_and_distinct_electronics
        one_shared_shot_charge_realization
        physical_saturation_and_adc_rounding_boundaries
        raw_only_rail_fallback_and_signed_output
        dense_merge_ramp_quantization_bound
        fractional_black_near_rail_continuity
        independent_two_bin_four_cfa_spectral_oracle
        repeatability_and_rng_isolation_on_success_and_error
        fixed_gaussian_draw_order
    """.split())),
    "config_edges": ("phase2_config", 7, tuple("""
        partial_overrides_canonicalization_and_revalidation
        schema_unknown_fields_and_scalar_structs
        misplaced_shared_electronics_reject
        path_scalar_and_adc_ranges
        gain_headroom_and_strict_merge_boundaries
        malformed_observed_raw_reject
        numeric_representation_and_rng_isolation
    """.split())),
    "noise": ("phase2_noise", 8, tuple("""
        independent_gaussian_read_residuals
        shared_poisson_covariance_and_path_variances
        shot_noise_cancels_from_path_difference
        wrong_exposure_and_correlated_read_models_rejected
        signed_dark_noise_before_adc_underflow
        shadow_merge_exact_quantizer_moments
        noisy_highlight_recovers_low_gain_observation
        electronic_noise_remains_signed_after_full_well_clipping
    """.split())),
    "raw_io": ("phase2_raw", 16, tuple("""
        independent_nonsquare_rowmajor_little_endian_bytes
        signed_float64_payload_and_negative_one_byte_oracle
        physical_saturation_distinct_from_observed_rail_validity
        all_payload_missing_truncated_and_extra_bytes_rejected
        raw_merged_and_diagnostic_corruption_rejected
        complete_metadata_and_exact_payload_association
        all_existing_destinations_preserved_without_overwrite
        inconsistent_simulation_results_rejected_before_staging
        late_publication_failure_removes_owned_files_and_staging
        path_and_manifest_size_boundaries
        portable_stems_and_original_json_key_validation
        runtime_payload_field_policy_and_hardlink_rejection
        native_python_merged_payload_ulp_tolerance
        dangling_symlink_export_and_demo_preflight
        tiny_and_extreme_scale_metadata_numeric_fidelity
        metadata_precision_failure_rejected_before_publication
    """.split())),
    "numerical_edges": ("phase2_numerical_edges", 8, tuple("""
        argument_seed_and_expected_array_rejection
        poisson_supported_limit_and_rng_isolation
        exact_zero_collection_preserves_electronics
        spectral_arithmetic_range_failures
        numeric_representation_equivalence
        both_readout_failures_restore_rng
        endpoint_safe_extreme_merge_arithmetic
        spectral_validation_before_zero_shortcuts
    """.split())),
    "spectral_properties": ("phase2_spectral", 7, tuple("""
        nonuniform_spectral_oracle_and_single_gain_parity
        qe_exposure_area_fill_and_flux_scaling
        conserved_bin_refinement_and_grid_order_rejection
        explicit_energy_conversion_reaches_both_paths_once
        zero_collection_retains_independent_electronic_readout
        input_immutability_and_integration_rng_isolation
        malformed_spectral_input_errors_reach_dual_entrypoint
    """.split())),
    "demo_contract": ("phase2_demo", 7, tuple("""
        fixed_fixture_identity_and_configuration
        binary_sizes_and_summary_from_readback
        deterministic_physics_and_rail_diagnostics
        noisy_fixture_variation_and_finite_validity
        caller_rng_and_same_process_repeat
        all_destinations_preflight_without_overwrite
        invalid_paths_and_unrelated_file_preservation
    """.split())),
}


# report field: (optional suite identity, count, pass field, name field, names)
# No suite identity or group list is synthesized where the historical schema
# did not record one. ISET's 14 tests remain an aggregate in this schema.
PHASE1_SUITES = {
    "core": ("phase1_core", 13, "passed", "tests", tuple("""
        independent_photon_electron_units
        exposure_intensity_area_qe_linearity
        zero_signal_endpoints
        all_bayer_phases_odd_dimensions
        energy_to_photon_si_conversion
        poisson_mean_variance_and_probabilities
        gaussian_read_noise_and_signed_dark
        full_well_and_adc_boundaries
        seed_reproducibility_and_rng_isolation
        noisy_boundary_seeds_and_late_failure_isolation
        invalid_configuration_and_signal_rejection
        controlled_spectral_fixtures
        poisson_shapes_and_zero_counts
    """.split())),
    "config_edges": ("config_edges", 4, "passed", "tests", tuple("""
        image_limits_without_large_allocation
        sparse_configuration_is_dense_and_equivalent
        local_spectral_overlap_tolerance
        single_and_touching_spectral_bins
    """.split())),
    "spectral_properties": ("spectral_properties", 6, "passed", "tests", tuple("""
        nonuniform_bins_spatial_oracle
        spectral_bin_split_invariance
        spectral_linear_additivity
        all_cfa_patterns_independent_oracle
        fractional_fill_exposure_density_scaling
        quantum_efficiency_photon_bound
    """.split())),
    "input_representation": ("input_representation", 7, "passed", "tests", tuple("""
        sparse_spectral_energy_inputs
        sparse_noiseless_readout
        sparse_seeded_noisy_readout
        sparse_one_bin_irradiance
        exact_integer_and_single_values
        sparse_poisson_equivalence
        complex_inputs_rejected
    """.split())),
    "fixture_edges": ("fixture_edges", 7, "passed", "tests", tuple("""
        degenerate_and_odd_shapes
        black_flat_and_zero_density
        ramp_endpoints_and_single_column
        checker_four_pixel_boundaries
        identical_spectral_planes
        invalid_fixture_inputs
        deterministic_without_rng_consumption
    """.split())),
    "numerical_edges": ("numerical_edges", 6, "passed", "tests", tuple("""
        zero_collection_with_extreme_finite_flux
        zero_irradiance_with_extreme_collection
        zero_exposure_retains_signed_read_noise
        read_noise_after_physical_saturation
        readout_overflow_restores_rng
        positive_collection_underflow_rejected
    """.split())),
    "poisson_edges": ("poisson_edges", 6, "passed", "tests", tuple("""
        mixed_means_nonsquare_indexing
        threshold_probability_continuity
        threshold_third_central_moment
        rounded_gaussian_discriminator
        supported_upper_mean_endpoint
        zero_means_consume_no_random_numbers
    """.split())),
    "raw_io": (None, 15, "status", "names", tuple("""
        asymmetric_row_major_little_endian
        scalar_roundtrip_all_bayer_patterns
        single_row_roundtrip_all_bayer_patterns
        single_column_roundtrip_all_bayer_patterns
        complete_metadata
        tiny_numeric_metadata_preservation
        single_wavelength_odd_shape
        overwrite_and_partial_pair_protection
        invalid_export_rejection
        invalid_metadata_rejection
        malformed_json_rejection
        shared_manifest_byte_limit
        truncated_and_extra_bytes
        payload_adc_bounds
        invalid_and_missing_paths
    """.split())),
    "demo_contract": ("demo_contract", 5, "passed", "tests", tuple("""
        core_only_scope_and_labels
        nine_frame_file_inventory
        independent_raw_payload_sizes
        successful_demo_preserves_rng
        existing_output_failure_preserves_rng_and_bytes
    """.split())),
    "provenance_tests": ("provenance", 9, "passed", "tests", tuple("""
        missing_metadata
        loose_branch
        detached_submodules
        packed_refs
        linked_worktree_commondir
        symbolic_chains_and_cycles
        invalid_roots_and_metadata
        unsupported_ref_spellings
        metadata_byte_limit
    """.split())),
    "iset": (None, 14, "status", None, ()),
}


def _suite(report, name, contract, phase, require, integer):
    identity, expected_count, expected_names = contract
    label = f"Phase {phase} {name}"
    gate = report.get(name)
    require(isinstance(gate, dict) and gate.get("suite") == identity
            and gate.get("status") == "passed" and gate.get("passed") is True,
            label + ": missing, misidentified or failed preserved numerical suite")
    count = integer(gate.get("test_count"), label + " test count", 1)
    tests = gate.get("tests")
    require(count == expected_count == len(expected_names)
            and isinstance(tests, list) and len(tests) == expected_count,
            label + ": complete frozen preserved test inventory/count is required")
    require(all(isinstance(test, dict) and test.get("name") == expected
                for test, expected in zip(tests, expected_names)),
            label + ": frozen preserved test names/order disagree")
    require(all(test.get("status") == "passed" and test.get("passed") is True for test in tests),
            label + ": missing or unpassed preserved individual test group")
    return count


def _phase1_suite(report, name, contract, require, integer):
    identity, expected_count, pass_field, name_field, expected_names = contract
    label = "Phase 1 " + name
    gate = report.get(name)
    require(isinstance(gate, dict), label + ": missing preserved numerical suite")
    if identity is not None:
        require(gate.get("suite") == identity, label + ": frozen preserved suite identity disagrees")
    require(gate.get(pass_field) is True if pass_field == "passed" else gate.get(pass_field) == "passed",
            label + ": required historical pass field disagrees")
    require(gate.get("passed", True) is True and gate.get("status", "passed") == "passed",
            label + ": contradictory preserved pass fields")
    count = integer(gate.get("test_count"), label + " test count", 1)
    require(count == expected_count, label + ": frozen preserved test count disagrees")
    if name_field is not None:
        names = gate.get(name_field)
        require(isinstance(names, list) and len(names) == expected_count == len(expected_names),
                label + ": complete historical name inventory is required")
        require(tuple(names) == expected_names, label + ": frozen historical test names/order disagree")
    return count


def check_preserved_reports(report, *, require, integer):
    """Check the nested Phase 3/2/1 inventories without altering their reports.

    The Phase 5 caller also invokes the original readers for report completion,
    source/runtime association and genuine ISET comparison checks. Callbacks
    keep all rejections in that caller's existing ArtifactError family.
    """
    require(isinstance(report, dict), "Complete preserved Phase 3 report is required")
    phase3_groups = sum(_suite(report, name, contract, 3, require, integer)
                        for name, contract in PHASE3_SUITES.items())
    previous = report.get("phase2")
    require(isinstance(previous, dict), "Complete preserved Phase 2 report is required")
    phase2_groups = sum(_suite(previous, name, contract, 2, require, integer)
                        for name, contract in PHASE2_SUITES.items())
    phase1 = previous.get("phase1")
    require(isinstance(phase1, dict), "Complete preserved Phase 1 report is required")
    phase1_groups = sum(_phase1_suite(phase1, name, contract, require, integer)
                        for name, contract in PHASE1_SUITES.items())
    require((phase3_groups, phase2_groups, phase1_groups) == (135, 62, 92),
            "Frozen preserved phase totals disagree")
    return phase3_groups, phase2_groups, phase1_groups
