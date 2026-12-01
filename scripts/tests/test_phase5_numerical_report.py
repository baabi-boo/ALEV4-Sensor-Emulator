"""Independent Python-only controls for Phase 5 report and failure gates.

Phase 5 pass flags below are HANDWRITTEN SYNTHETIC TEST DATA. The nested
Phase 4 report includes the FULL preserved inventories: 111 Phase 4 groups,
135 Phase 3 groups, 62 Phase 2 groups, and 92 Phase 1 groups in their original
report schemas. That report and the Phase 1--4 failure reports are unchanged
historical evidence from the versioned Phase 4 local record. Their composition
is not a Phase 5 numerical run, release, or evidence of process independence. No native runtime,
ignored output or production MATLAB source is read by these tests.
"""
from copy import deepcopy
import importlib.util
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "scripts/verify_phase5_artifacts.py"
SPEC = importlib.util.spec_from_file_location("phase5_report_verifier", SCRIPT)
verifier = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(verifier)
EVIDENCE = ROOT / "docs/evidence/phase4/local/phase4/validation"
HISTORICAL = json.loads((EVIDENCE / "phase4-validation.json").read_text(encoding="utf-8"))

# Frozen independently of the verifier. The ordered group names themselves
# come from the unchanged, versioned historical JSON fixture, never candidate
# MATLAB source or the production report-contract constants.
PRESERVED_PATHS = {3: ("phase4", "phase3"), 2: ("phase4", "phase3", "phase2"),
                   1: ("phase4", "phase3", "phase2", "phase1")}
PRESERVED_SUITES = {
    3: {"geometry": ("phase3_geometry", 12), "geometry_edges": ("phase3_geometry_edges", 10),
        "sampling": ("phase3_sampling", 13), "optics": ("phase3_optics", 15),
        "integration": ("phase3_integration", 12), "spatial_io": ("phase3_artifacts", 28),
        "numerical_edges": ("phase3_numerical_edges", 17), "demo_contract": ("phase3_demo", 14),
        "iset_spatial": ("phase3_iset", 14)},
    2: {"core": ("phase2_core", 9), "config_edges": ("phase2_config", 7),
        "noise": ("phase2_noise", 8), "raw_io": ("phase2_raw", 16),
        "numerical_edges": ("phase2_numerical_edges", 8),
        "spectral_properties": ("phase2_spectral", 7), "demo_contract": ("phase2_demo", 7)},
}
# Original Phase 1 identity, count, pass field and optional name-list field.
PHASE1_SUITES = {
    "core": ("phase1_core", 13, "passed", "tests"),
    "config_edges": ("config_edges", 4, "passed", "tests"),
    "spectral_properties": ("spectral_properties", 6, "passed", "tests"),
    "input_representation": ("input_representation", 7, "passed", "tests"),
    "fixture_edges": ("fixture_edges", 7, "passed", "tests"),
    "numerical_edges": ("numerical_edges", 6, "passed", "tests"),
    "poisson_edges": ("poisson_edges", 6, "passed", "tests"),
    "raw_io": (None, 15, "status", "names"),
    "demo_contract": ("demo_contract", 5, "passed", "tests"),
    "provenance_tests": ("provenance", 9, "passed", "tests"),
    "iset": (None, 14, "status", None),
}

# Independently frozen required inventories. Never use the verifier constants
# to manufacture positive fixtures: deleting a required group must break tests.
GROUPS = {
    "profile": ("phase5_profile", """
        explicit_reference_and_defaults
        strict_profile_schema_and_arguments
        reference_scale_numeric_domain
        complete_mapping_required_no_inference
        matrix_and_white_balance_domains
        exact_color_domain_descriptors
        assumption_text_bounds
        source_id_row_uniqueness_bounds
        dense_binary64_canonicalization
        singular_forward_matrices
        preconversion_shape_guards
        rng_and_input_immutability
    """.split()),
    "normalization": ("phase5_normalization", """
        single_fractional_black_signed_values_and_exact_schema
        minimal_decoded_observations_unknown_diagnostics
        partial_known_diagnostic_replay
        strict_logical_diagnostics_and_rail_consistency
        independent_dual_handoff_and_both_invalid_fallback
        single_inaccessible_truth_does_not_correct_values
        dual_retained_merge_and_truth_are_ignored
        complete_configuration_resolution_and_canonical_agreement
        all_cfa_crop_parities_and_direct_geometry_identity
        geometry_binding_conflicts_reject
        legacy_spatial_envelope_observation_selection
        enabled_structured_single_and_dual_observations
        structured_spatial_readout_excludes_retained_baseline
        disabled_models_keep_actual_legacy_dispatch
        raw_type_range_shape_and_layout_rejections
        recognized_source_identity_and_missing_observations
        whole_source_profile_configuration_preflight
        explicit_overflow_and_nonzero_underflow_rejections
        rng_purity_repeatability_and_input_immutability
    """.split()),
    "demosaic": ("phase5_demosaic", """
        exact_output_schema_domains_and_logical_masks
        constant_channel_isolation_all_patterns_and_shapes
        own_samples_bit_preserved_including_signed_zero_and_subnormals
        exhaustive_impulses_independent_scalar_reference
        signed_ramps_edges_and_colour_coded_scalar_reference
        explicit_two_by_two_and_repeated_reflection_weights
        crop_adjusted_cfa_parity_and_equivalent_interior_support
        each_unusable_contributor_propagates_without_renormalization
        reconstruction_knownness_exhaustive_four_contributor_truth_table
        mixed_unknown_and_known_invalid_masks_all_patterns
        strict_descriptor_and_cfa_validation
        numeric_input_shape_type_and_finiteness_validation
        logical_mask_shape_and_canonical_truth_validation
        numeric_representations_sparse_inputs_rng_and_immutability
        sparse_size_preflight_before_dense_and_rgb_allocation
        finite_extremes_signed_cancellation_and_wrong_model_controls
    """.split()),
    "mapping": ("phase5_mapping", """
        explicit_camera_mapping_and_metadata
        camera_orientation_channel_and_white_balance_controls
        singular_identity_and_zero_forward_matrices
        exhaustive_usable_known_valid_support
        exact_nonzero_support_and_matrix_underflow
        published_xyz_basis_neutral_and_signed_anchors
        independent_primary_derived_xyz
        published_aces_ap0_basis_neutral_and_signed_anchors
        published_transpose_and_channel_controls
        last_axis_shapes_and_numeric_representations
        strict_masks_profiles_inputs_and_finite_values
        white_balance_and_matrix_numeric_boundaries
        represented_size_preflight_before_sparse_expansion
        success_failure_rng_and_input_isolation
    """.split()),
    "logc4": ("phase5_logc4", """
        independent_forward_equation_anchors
        independent_inverse_equation_anchors
        appendix_b_rounded_neutral_vectors
        branch_thresholds_and_representable_neighbors
        piecewise_continuity_and_matching_slopes
        signed_and_overrange_component_values
        monotone_nondecrease_in_both_domains
        signed_and_extreme_round_trips
        shape_and_numeric_representation_preservation
        caller_input_and_rng_preservation
        malformed_nonfinite_and_extra_argument_rejections
        intermediate_and_result_overflow_rejections
        represented_value_bound_before_densification
        independent_wrong_model_controls
    """.split()),
    "pipeline": ("phase5_pipeline", """
        unmapped_exact_schema_and_camera_rgb_stop
        mapped_independent_scalar_chain_and_curve_sources
        direct_single_and_dual_legacy_readouts
        spatial_single_and_dual_source_identity
        structured_single_and_dual_observed_selection
        structured_spatial_selected_readout_not_baseline
        configuration_resolution_matches_normalizer
        all_cfa_crop_parities_and_direct_geometry
        unknown_partial_and_known_diagnostic_replay
        observed_inputs_ignore_hidden_truth_and_retained_merge
        mapped_masks_and_known_valid_zero_rows
        exact_operation_order_and_empty_stage_contract
        complete_nested_schema_mutations_reject
        all_numeric_logical_leaf_native_classes_reject
        fixed_domain_unit_stage_and_source_labels_reject
        every_deterministic_stage_value_mutation_rejects
        derived_masks_and_invalid_diagnostic_mutations_reject
        profile_configuration_and_geometry_mismatches_reject
        whole_input_and_retained_replay_preflight_closure
        numeric_failures_shapes_and_signed_zero_bits
        success_failure_rng_repeatability_and_input_immutability
    """.split()),
    "preview": ("phase5_preview", """
        neutral_srgb_anchors
        independent_awg4_xyz_srgb_color
        explicit_exposure_and_clipping
        signed_linear_values_only_clip_in_preview
        unmapped_domain_requires_explicit_assumption
        camera_preview_selects_camera_stage
        unusable_contributor_visualization
        known_physical_invalidity_visualization
        unknown_physical_state_retained
        strict_option_validation
        finite_exposure_boundaries_and_overflow
        scientific_result_and_rng_unchanged
        preview_metadata_and_source_identity
    """.split()),
    "artifact_io": ("phase5_artifacts", """
        in_memory_mapped_and_unmapped_exact_native_roundtrips
        all_source_kinds_exact_binary64_and_unchanged_independent_copies
        independent_asymmetric_rgb_uint16_and_matrix_c_order_bytes
        strict_native_producer_rejection_before_staging
        rehashed_observations_stages_masks_domains_and_mapping_corruption
        strict_typed_fields_classes_shapes_and_role_units
        contiguous_offsets_lengths_totals_and_no_padding
        strict_json_wire_kinds_unicode_duplicates_and_byte_bound
        strict_manifest_identity_provenance_runtime_and_source_checksums
        payload_hash_truncation_nonfinite_and_canonical_logical_bytes
        original_source_hashes_repaired_hashes_and_projection_replay
        strict_source_binding_fields_names_inventory_and_bounds
        exact_inventory_and_no_symbolic_or_hard_links
        canonical_paths_no_overwrite_and_source_destination_disjointness
        typed_tree_node_depth_container_and_sample_bounds
        caller_rng_file_handles_and_independent_repeat_bytes
        preexisting_stages_and_ambiguous_creation_preserved
        injected_write_and_source_copy_failure_owned_cleanup
        injected_publication_failure_and_substituted_identity_cleanup
        injected_read_write_and_source_close_failures
        nested_source_owned_cleanup_preserves_foreign_content
    """.split()),
    "demo_contract": ("phase5_demo", """
        fixed_inventory_and_seeded_same_runtime_repeatability
        signed_domains_four_cfas_and_explicit_mapping_assumptions
        source_selection_ignores_hidden_maps_and_spatial_baseline
        rails_unknown_diagnostics_and_separate_display_policy
        fourteen_real_native_readbacks_previews_and_actual_file_hashes
        existing_destinations_unsafe_paths_and_symlink_ancestors_reject
        missing_dependency_fails_before_generation_or_creation
        failure_cleanup_completion_order_and_foreign_stage_preservation
        publication_failure_nested_destination_and_summary_integrity
    """.split()),
    "numerical_edges": ("phase5_numerical_edges", """
        signed_subnormal_normalization_interpolation_and_amplification
        later_scales_cannot_rescue_invalid_normalization_intermediates
        finite_signed_camera_extremes_and_separate_preview
        known_invalid_samples_do_not_suppress_arithmetic_rejections
        cancelled_and_underflowed_outputs_keep_contributor_knowledge
        dual_rail_rescue_unknown_and_saturated_support_through_preview
        represented_numeric_node_depth_and_field_inventory_boundaries
        ignored_nested_history_obeys_public_preflight_bounds
        exact_source_reservation_through_mapped_and_unmapped_development
        public_preflight_precedes_sparse_conversion_and_numeric_scan
    """.split()),
}
EXPECTED_COUNTS = (12, 19, 16, 14, 14, 21, 13, 21, 9, 10)

FAILURE_CASES = (
    ('core_only_never_accepted', None, 'core_only', False),
    ('missing_submodules', 'ALEV4:MissingSubmodules', 'failed', False),
    ('missing_setup', 'Octave:undefined-function', 'failed', False),
    ('missing_iset_entrypoint', 'ALEV4:ISETCamNotOnPath', 'failed', False),
    ('missing_iset_required_api', 'ALEV4:ISETPathConflict', 'failed', False),
    ('missing_phase4_runner', 'Octave:undefined-function', 'failed', False),
    ('profile_missing', '', 'failed', False),
    ('profile_skipped', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('profile_malformed', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('profile_false_suite_flag', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('profile_false_group_flag', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('profile_skipped_group', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('profile_test_count_mismatch', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('profile_missing_inventory', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('normalization_missing', '', 'failed', False),
    ('normalization_skipped', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('normalization_malformed', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('normalization_false_suite_flag', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('normalization_false_group_flag', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('normalization_skipped_group', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('normalization_test_count_mismatch', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('normalization_missing_inventory', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('demosaic_missing', '', 'failed', False),
    ('demosaic_skipped', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('demosaic_malformed', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('demosaic_false_suite_flag', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('demosaic_false_group_flag', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('demosaic_skipped_group', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('demosaic_test_count_mismatch', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('demosaic_missing_inventory', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('mapping_missing', '', 'failed', False),
    ('mapping_skipped', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('mapping_malformed', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('mapping_false_suite_flag', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('mapping_false_group_flag', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('mapping_skipped_group', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('mapping_test_count_mismatch', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('mapping_missing_inventory', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('logc4_missing', '', 'failed', False),
    ('logc4_skipped', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('logc4_malformed', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('logc4_false_suite_flag', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('logc4_false_group_flag', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('logc4_skipped_group', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('logc4_test_count_mismatch', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('logc4_missing_inventory', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('pipeline_missing', '', 'failed', False),
    ('pipeline_skipped', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('pipeline_malformed', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('pipeline_false_suite_flag', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('pipeline_false_group_flag', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('pipeline_skipped_group', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('pipeline_test_count_mismatch', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('pipeline_missing_inventory', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('preview_missing', '', 'failed', False),
    ('preview_skipped', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('preview_malformed', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('preview_false_suite_flag', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('preview_false_group_flag', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('preview_skipped_group', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('preview_test_count_mismatch', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('preview_missing_inventory', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('artifact_io_missing', '', 'failed', False),
    ('artifact_io_skipped', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('artifact_io_malformed', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('artifact_io_false_suite_flag', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('artifact_io_false_group_flag', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('artifact_io_skipped_group', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('artifact_io_test_count_mismatch', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('artifact_io_missing_inventory', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('demo_contract_missing', '', 'failed', False),
    ('demo_contract_skipped', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('demo_contract_malformed', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('demo_contract_false_suite_flag', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('demo_contract_false_group_flag', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('demo_contract_skipped_group', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('demo_contract_test_count_mismatch', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('demo_contract_missing_inventory', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('numerical_edges_missing', '', 'failed', False),
    ('numerical_edges_skipped', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('numerical_edges_malformed', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('numerical_edges_false_suite_flag', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('numerical_edges_false_group_flag', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('numerical_edges_skipped_group', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('numerical_edges_test_count_mismatch', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('numerical_edges_missing_inventory', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('nonscalar_suite', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('missing_suite_status', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('malformed_suite_status', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('missing_suite_pass_flag', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('numeric_suite_pass_flag', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('nonscalar_suite_pass_flag', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('missing_test_count', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('fractional_test_count', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('nonfinite_test_count', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('complex_test_count', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('logical_test_count', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('nonscalar_test_count', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('empty_inventory', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('malformed_inventory', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('missing_group_name', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('blank_group_name', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('malformed_group_name', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('matrix_group_name', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('duplicate_group_names', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('missing_group_status', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('malformed_group_status', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('missing_group_pass_flag', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('numeric_group_pass_flag', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('nonscalar_group_pass_flag', 'ALEV4:Phase5SuiteFailed', 'failed', False),
    ('phase3_empty', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase3_nonscalar', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase3_missing_status', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase3_malformed_status', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase3_core_only', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase3_false_flag', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase3_missing_flag', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase3_numeric_flag', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase2_missing_requirement', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase2_false_requirement', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase2_numeric_requirement', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase2_missing', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase2_empty', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase2_nonscalar', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase2_missing_status', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase2_malformed_status', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase2_core_only', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase2_false_flag', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase2_missing_flag', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase2_numeric_flag', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase1_missing_requirement', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase1_false_requirement', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase1_numeric_requirement', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase1_missing', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase1_empty', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase1_nonscalar', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase1_missing_status', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase1_malformed_status', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase1_core_only', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase1_false_flag', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase1_missing_flag', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase1_numeric_flag', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('iset_spatial_missing', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('iset_spatial_empty', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('iset_spatial_nonscalar', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('iset_spatial_missing_status', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('iset_spatial_malformed_status', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('iset_spatial_skipped', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('iset_spatial_false_flag', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('iset_spatial_missing_flag', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('iset_spatial_numeric_flag', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('iset_spatial_false_group', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('iset_spatial_skipped_group', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('iset_spatial_missing_inventory', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('iset_spatial_count_mismatch', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('iset_missing', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('iset_empty', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('iset_nonscalar', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('iset_missing_status', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('iset_malformed_status', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('iset_skipped', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('iset_failed', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('iset_missing_count', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('iset_zero_count', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('iset_fractional_count', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('iset_numeric_flag_as_count', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase4_empty', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase4_nonscalar', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase4_missing_status', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase4_malformed_status', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase4_core_only', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase4_false_flag', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase4_missing_flag', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase4_numeric_flag', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase3_missing_requirement', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase3_false_requirement', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase3_numeric_requirement', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase3_missing', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase4_config_missing', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase4_config_skipped', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase4_config_false_group', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase4_config_missing_inventory', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase4_core_missing', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase4_core_skipped', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase4_core_false_group', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase4_core_missing_inventory', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase4_noise_missing', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase4_noise_skipped', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase4_noise_false_group', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase4_noise_missing_inventory', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase4_rng_missing', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase4_rng_skipped', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase4_rng_false_group', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase4_rng_missing_inventory', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase4_sequence_missing', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase4_sequence_skipped', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase4_sequence_false_group', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase4_sequence_missing_inventory', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase4_spatial_missing', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase4_spatial_skipped', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase4_spatial_false_group', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase4_spatial_missing_inventory', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase4_artifact_io_missing', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase4_artifact_io_skipped', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase4_artifact_io_false_group', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase4_artifact_io_missing_inventory', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase4_demo_contract_missing', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase4_demo_contract_skipped', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase4_demo_contract_false_group', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase4_demo_contract_missing_inventory', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase4_numerical_edges_missing', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase4_numerical_edges_skipped', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase4_numerical_edges_false_group', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('phase4_numerical_edges_missing_inventory', 'ALEV4:Phase4Prerequisite', 'failed', False),
    ('late_assertion', 'ALEV4:InjectedPhase5Failure', 'failed', False),
    ('initial_report_write_failure', 'ALEV4:ReportWrite', 'passed', True),
    ('final_report_write_failure', 'ALEV4:ReportWrite', 'running', False),
    ('failure_report_write_failure', 'ALEV4:ReportWrite', 'running', False),
    ('process_failure_after_success', 'ALEV4:InjectedProcessFailure', 'passed', False),
)

NONTRUE = (False, 0, 1, 1.0, "true", "passed", None, [], {})
LAYERS = ((), ("phase4",), ("phase4", "phase3"),
          ("phase4", "phase3", "phase2"), ("phase4", "phase3", "phase2", "phase1"))


def synthetic_report():
    """Compose 149 fake Phase 5 groups and FULL original prior inventories.

    Earlier reports are retained verbatim, including Phase 1's string lists
    and aggregate ISET status/count. No scientific suite executes here.
    """
    previous = deepcopy(HISTORICAL)
    report = {"schema_version": "1.0", "phase": 5, "status": "passed", "phase5_passed": True,
        "phase4_required": True, "calibrated_alev4": False, "fixture_only": True,
        "runtime": previous["runtime"], "runtime_version": previous["runtime_version"],
        "provenance": deepcopy(previous["provenance"]), "phase4": previous}
    for name, (identity, groups) in GROUPS.items():
        report[name] = {"suite": identity, "status": "passed", "passed": True,
            "test_count": len(groups), "tests": [{"name": group, "status": "passed", "passed": True} for group in groups]}
    return report


def failure_report(phase):
    """Historical prior controls plus explicit fake Phase 5 control records."""
    if phase < 5:
        return json.loads((EVIDENCE / f"phase{phase}-runner-failures.json").read_text(encoding="utf-8"))
    engine = HISTORICAL["runtime_version"]
    scenarios = [{"scenario": name, "status": "passed", "observed_error": error,
        "process_exit": 0 if error is None else 1, "observed_report_status": status,
        "observed_phase5_passed": status == "passed", "stale_success_removed": not initial,
        "report_invalidation_possible": not initial, "current_process_failure_required": error is not None,
        "runtime_version": engine} for name, error, status, initial in FAILURE_CASES]
    return {"status": "passed", "test": "phase5_runner_failure_contract", "fixture_suites_only": True,
        "numerical_acceptance_executed": False, "iset_computation_executed": False,
        "positive_fixture_control_count": 1, "scenario_count": 219, "nonzero_process_scenarios": 218,
        "required_phase5_suites": list(GROUPS),
        "unchanged_copied_source_sha256": {name: "a" * 64 for name in
            ("run_phase5_tests.m", "setup_project.m", "+alev4/sourceProvenance.m")},
        "control_runtime": "GNU Octave", "control_runtime_version": engine, "scenarios": scenarios}


def at(value, path):
    for key in path:
        value = value[key]
    return value


class Phase5NumericalReportTests(unittest.TestCase):
    def reject(self, mutate, message=""):
        report = synthetic_report()
        mutate(report)
        with self.assertRaisesRegex(verifier.ArtifactError, message):
            verifier.check_numerical_report(report)

    def test_complete_artificial_report_and_unchanged_prior_evidence(self):
        report = synthetic_report()
        original = deepcopy(report)
        source, engine, groups, p4, p3, p2 = verifier.check_numerical_report(report, HISTORICAL["provenance"]["repository_head"])
        self.assertEqual(tuple(len(names) for _, names in GROUPS.values()), EXPECTED_COUNTS)
        self.assertEqual((groups, p4, p3, p2), (149, 111, 135, 62))
        self.assertEqual(engine, ("GNU Octave", "9.4.0"))
        self.assertEqual(source["repository_head"], HISTORICAL["provenance"]["repository_head"])
        self.assertEqual(report, original)
        self.assertEqual(report["phase4"], HISTORICAL)
        self.assertTrue(report["fixture_only"])
        for phase, suites in PRESERVED_SUITES.items():
            previous = at(report, PRESERVED_PATHS[phase])
            for name, (identity, count) in suites.items():
                with self.subTest(phase=phase, name=name):
                    self.assertEqual(previous[name]["suite"], identity)
                    self.assertEqual(previous[name]["test_count"], count)
                    self.assertEqual(len(previous[name]["tests"]), count)
            self.assertEqual(sum(count for _, count in suites.values()), 135 if phase == 3 else 62)
        phase1 = at(report, PRESERVED_PATHS[1])
        for name, (identity, count, pass_field, name_field) in PHASE1_SUITES.items():
            with self.subTest(phase=1, name=name):
                self.assertEqual(phase1[name].get("suite"), identity)
                self.assertEqual(phase1[name]["test_count"], count)
                self.assertEqual(phase1[name][pass_field], True if pass_field == "passed" else "passed")
                if name_field is not None:
                    self.assertEqual(len(phase1[name][name_field]), count)
        self.assertEqual(sum(contract[1] for contract in PHASE1_SUITES.values()), 92)
        self.assertNotIn("tests", phase1["iset"])
        self.assertNotIn("names", phase1["iset"])

    def test_each_required_suite_schema_identity_and_flags(self):
        for name in GROUPS:
            for key in ("suite", "status", "passed", "test_count", "tests"):
                with self.subTest(name=name, missing=key):
                    self.reject(lambda r: r[name].pop(key), name)
            for wrong in (None, [], True, "passed", 5):
                with self.subTest(name=name, suite=wrong):
                    self.reject(lambda r: r.__setitem__(name, wrong), name)
            for key, values in (("suite", ("phase5_other", name, None)),
                ("status", ("skipped", "not_run", "failed", "core_only", "Passed", True)), ("passed", NONTRUE)):
                for value in values:
                    with self.subTest(name=name, key=key, value=value):
                        self.reject(lambda r: r[name].__setitem__(key, value), name)
            with self.subTest(missing_suite=name):
                self.reject(lambda r: r.pop(name), name)

    def test_every_group_is_required_even_with_reduced_declared_count(self):
        for name, (_, groups) in GROUPS.items():
            for index in range(len(groups)):
                def omit(report):
                    report[name]["tests"].pop(index)
                    report[name]["test_count"] -= 1
                with self.subTest(name=name, missing=groups[index]):
                    self.reject(omit, "complete frozen test inventory/count")

    def test_each_group_name_and_order_are_frozen(self):
        for name, (_, groups) in GROUPS.items():
            for index in range(len(groups)):
                with self.subTest(name=name, index=index):
                    self.reject(lambda r: r[name]["tests"][index].__setitem__("name", "invented"), "names/order")
            def swap(report):
                report[name]["tests"][0], report[name]["tests"][1] = report[name]["tests"][1], report[name]["tests"][0]
            with self.subTest(reorder=name):
                self.reject(swap, "names/order")
            with self.subTest(duplicate=name):
                self.reject(lambda r: r[name]["tests"][1].update(r[name]["tests"][0]), "names/order")

    def test_equal_count_suite_swaps_cannot_be_relabelled(self):
        for left, right in (("mapping", "logc4"), ("pipeline", "artifact_io")):
            def swap(report):
                report[left], report[right] = report[right], report[left]
                report[left]["suite"], report[right]["suite"] = GROUPS[left][0], GROUPS[right][0]
            with self.subTest(left=left, right=right):
                self.reject(swap, "names/order")

    def test_each_group_requires_actual_passed_true(self):
        for name, (_, groups) in GROUPS.items():
            for index in range(len(groups)):
                for key, value in (("status", "skipped"), ("passed", False)):
                    with self.subTest(name=name, index=index, key=key):
                        self.reject(lambda r: r[name]["tests"][index].__setitem__(key, value), "unpassed")
            for value in NONTRUE:
                with self.subTest(name=name, truthiness=value):
                    self.reject(lambda r: r[name]["tests"][0].__setitem__("passed", value), "unpassed")

    def test_wrong_counts_inventories_and_group_wire_types_reject(self):
        for name in GROUPS:
            for value in (True, False, -1, 0, 1, 1.5, float("inf"), float("nan"), "12", None, [], {}):
                with self.subTest(name=name, count=value):
                    self.reject(lambda r: r[name].__setitem__("test_count", value), name)
            for value in (None, {}, "tests", 1, True):
                with self.subTest(name=name, tests=value):
                    self.reject(lambda r: r[name].__setitem__("tests", value), name)
            for value in (None, [], "passed", True, 1):
                with self.subTest(name=name, group=value):
                    self.reject(lambda r: r[name]["tests"].__setitem__(0, value), name)
            def extra(report):
                report[name]["tests"].append({"name": "extra", "status": "passed", "passed": True})
                report[name]["test_count"] += 1
            with self.subTest(extra=name):
                self.reject(extra, "complete frozen")

    def test_mathematically_integral_json_numbers_are_valid(self):
        report = synthetic_report()
        report["phase"] = 5.0
        for name in GROUPS:
            report[name]["test_count"] = float(report[name]["test_count"])
        self.assertEqual(verifier.check_numerical_report(report)[2:], (149, 111, 135, 62))

    def test_top_level_completion_flags_are_strict(self):
        for report in (None, [], "passed", 5, True):
            with self.subTest(report=report), self.assertRaises(verifier.ArtifactError):
                verifier.check_numerical_report(report)
        for key, values in (("schema_version", (None, 1, "2.0")), ("phase", (True, 4, 5.5, "5")),
            ("status", (None, "skipped", "core_only", "failed", True)), ("phase5_passed", NONTRUE),
            ("phase4_required", NONTRUE), ("calibrated_alev4", (True, 0, "false", None))):
            for value in values:
                with self.subTest(key=key, value=value):
                    self.reject(lambda r: r.__setitem__(key, value))

    def test_every_preserved_phase_is_required(self):
        for number, path in zip((4, 3, 2, 1), LAYERS[1:]):
            with self.subTest(missing=number):
                self.reject(lambda r: at(r, path[:-1]).pop(path[-1]))
            for key, value in ((f"phase{number}_passed", False), ("status", "core_only")):
                with self.subTest(phase=number, key=key):
                    self.reject(lambda r: at(r, path).__setitem__(key, value))
            if number > 1:
                with self.subTest(requirement=number):
                    self.reject(lambda r: at(r, path).__setitem__(f"phase{number-1}_required", False))

    def test_all_phase4_suites_and_earlier_iset_evidence_remain_checked(self):
        for name in ("config", "core", "noise", "rng", "sequence", "spatial", "artifact_io", "demo_contract", "numerical_edges"):
            with self.subTest(prior_suite=name):
                self.reject(lambda r: r["phase4"].pop(name), name)
        self.reject(lambda r: r["phase4"]["phase3"]["iset_spatial"].__setitem__("status", "skipped"))
        self.reject(lambda r: r["phase4"]["phase3"]["phase2"]["phase1"]["iset"].__setitem__("status", "skipped"))
        self.reject(lambda r: r["phase4"]["phase3"]["iset_spatial"]["metrics"]["fixtures"].pop("checker"))

    def test_source_runtime_and_expected_revision_association(self):
        for path in LAYERS:
            for key, value in (("runtime", "Python"), ("runtime_version", "changed")):
                with self.subTest(path=path, key=key):
                    self.reject(lambda r: at(r, path).__setitem__(key, value))
            for key in ("repository_head", "isetcam_head", "isethdrsensor_head"):
                for value in ("", "2" * 40, "A" * 40, True):
                    with self.subTest(path=path, head=key, value=value):
                        self.reject(lambda r: at(r, path)["provenance"].__setitem__(key, value))
        for expected in ("2" * 40, "A" * 40, "", "short", True, []):
            with self.subTest(expected=expected), self.assertRaises(verifier.ArtifactError):
                verifier.check_numerical_report(synthetic_report(), expected)
        self.reject(lambda r: r["provenance"].__setitem__("meaning", "proof of clean execution"))


class Phase5RunnerFailureReportTests(unittest.TestCase):
    engine = (HISTORICAL["runtime"], HISTORICAL["runtime_version"])

    def reject(self, phase, mutate):
        report = failure_report(phase)
        mutate(report)
        with self.assertRaises(verifier.ArtifactError):
            verifier.check_runner_failure_report(report, phase, self.engine)

    def test_complete_historical_and_explicit_fake_failure_inventory(self):
        self.assertEqual([verifier.check_runner_failure_report(failure_report(phase), phase, self.engine)
                          for phase in range(1, 6)], [1, 5, 43, 163, 219])
        self.assertFalse(failure_report(5)["numerical_acceptance_executed"])
        self.assertFalse(failure_report(5)["iset_computation_executed"])

    def test_missing_wrong_identity_failed_and_extra_report_fields_reject(self):
        for phase in range(1, 6):
            for key, value in (("test", "phase5_passed"), ("status", "skipped"), ("invented", True)):
                with self.subTest(phase=phase, key=key):
                    self.reject(phase, lambda r: r.__setitem__(key, value))

    def test_all_scenarios_required_and_ordered_even_when_counts_repaired(self):
        for phase in range(2, 6):
            def remove(report):
                report["scenarios"].pop()
                if phase >= 3:
                    report["scenario_count"] -= 1
                    report["nonzero_process_scenarios"] -= 1
            with self.subTest(phase=phase, missing=True):
                self.reject(phase, remove)
            with self.subTest(phase=phase, reversed=True):
                self.reject(phase, lambda r: r["scenarios"].reverse())
        for index in range(219):
            with self.subTest(phase5_scenario=index):
                self.reject(5, lambda r: r["scenarios"][index].__setitem__("scenario", "invented"))

    def test_every_failure_requires_current_nonzero_process_status(self):
        self.reject(1, lambda r: r.__setitem__("nonzero_exit", 0))
        for phase in range(2, 6):
            report = failure_report(phase)
            for index, scenario in enumerate(report["scenarios"]):
                if phase >= 3 and scenario["observed_error"] is None:
                    continue
                with self.subTest(phase=phase, index=index):
                    self.reject(phase, lambda r: r["scenarios"][index].__setitem__(
                        "nonzero_exit" if phase == 2 else "process_exit", 0))

    def test_core_only_and_stale_success_boundaries_remain_distinct(self):
        for phase in (3, 4, 5):
            for key, value in (("process_exit", 1), (f"observed_phase{phase}_passed", True),
                               ("current_process_failure_required", True)):
                with self.subTest(phase=phase, core_key=key):
                    self.reject(phase, lambda r: r["scenarios"][0].__setitem__(key, value))
            initial = next(index for index, record in enumerate(failure_report(phase)["scenarios"])
                           if record["scenario"] == "initial_report_write_failure")
            for key in ("stale_success_removed", "report_invalidation_possible"):
                with self.subTest(phase=phase, key=key):
                    self.reject(phase, lambda r: r["scenarios"][initial].__setitem__(key, True))
            self.reject(phase, lambda r: r["scenarios"][initial].__setitem__(f"observed_phase{phase}_passed", False))

    def test_failure_runtime_truthiness_inventory_and_hash_identity(self):
        for phase in (3, 4, 5):
            for key, value in (("numerical_acceptance_executed", True), ("fixture_suites_only", 1),
                ("control_runtime", "MATLAB"), ("control_runtime_version", "different"),
                ("scenario_count", True), ("nonzero_process_scenarios", 0)):
                with self.subTest(phase=phase, key=key):
                    self.reject(phase, lambda r: r.__setitem__(key, value))
            for key, value in (("runtime_version", "different"), ("process_exit", True), ("status", "failed"),
                ("stale_success_removed", 1), ("current_process_failure_required", 1)):
                with self.subTest(phase=phase, scenario_key=key):
                    self.reject(phase, lambda r: r["scenarios"][1].__setitem__(key, value))
        for phase in (4, 5):
            self.reject(phase, lambda r: r.__setitem__("iset_computation_executed", True))
            self.reject(phase, lambda r: r[f"required_phase{phase}_suites"].pop())
            self.reject(phase, lambda r: r["unchanged_copied_source_sha256"].pop("setup_project.m"))
            self.reject(phase, lambda r: r["unchanged_copied_source_sha256"].__setitem__("setup_project.m", "short"))


class Phase5NumericalCliTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory(prefix="phase5-report-only-")
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        scripts = self.root / "verifiers"
        scripts.mkdir()
        for name in [*(f"verify_phase{phase}_artifacts.py" for phase in range(1, 6)),
                     "phase5_reference.py", "phase5_report_contract.py"]:
            shutil.copyfile(ROOT / "scripts" / name, scripts / name)
        shutil.copytree(ROOT / "fixtures/phase5", self.root / "fixtures/phase5")
        self.script = scripts / SCRIPT.name
        self.outputs = self.root / "outputs"
        self.validation = self.outputs / "validation"
        self.validation.mkdir(parents=True)
        self.report = self.validation / "phase5-validation.json"

    def fail_cli(self, report=None, content=None):
        self.report.write_text(json.dumps(synthetic_report() if report is None else report) if content is None else content)
        result = subprocess.run([sys.executable, str(self.script), str(self.outputs)],
            cwd=self.root, env={**os.environ, "PATH": ""}, capture_output=True, text=True, timeout=20)
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assertEqual(result.stdout, "")
        self.assertIn("FAIL:", result.stderr)
        self.assertNotIn("Traceback", result.stderr)
        return result.stderr

    def test_complete_report_requires_all_five_failure_reports_then_demo(self):
        for phase in range(1, 6):
            self.assertIn(f"phase{phase}-runner-failures.json", self.fail_cli())
            (self.validation / f"phase{phase}-runner-failures.json").write_text(json.dumps(failure_report(phase)))
        self.assertIn("Missing/unreadable artifact directory", self.fail_cli())
        self.assertFalse((self.root / "matlab").exists())

    def test_every_truncated_suite_fails_before_artifacts(self):
        for name in GROUPS:
            report = synthetic_report()
            report[name]["test_count"] = 1
            report[name]["tests"] = report[name]["tests"][:1]
            with self.subTest(name=name):
                self.assertIn(name + ": complete frozen", self.fail_cli(report))

    def test_preserved_truncations_with_repaired_counts_fail_before_artifacts(self):
        for phase, suites in PRESERVED_SUITES.items():
            for name in suites:
                report = synthetic_report()
                gate = at(report, PRESERVED_PATHS[phase])[name]
                gate["test_count"] = 1
                gate["tests"] = gate["tests"][:1]
                with self.subTest(phase=phase, name=name):
                    self.assertIn(f"Phase {phase} {name}: complete frozen preserved", self.fail_cli(report))
        for name in PHASE1_SUITES:
            report = synthetic_report()
            at(report, PRESERVED_PATHS[1])[name]["test_count"] -= 1
            with self.subTest(phase=1, name=name):
                self.assertIn(f"Phase 1 {name}: frozen preserved test count", self.fail_cli(report))

    def test_strict_json_rejects_duplicate_nonfinite_and_truncated_reports(self):
        original = json.dumps(synthetic_report())
        for content in (original.replace('"phase": 5', '"phase": 5, "phase": 5', 1),
                        original.replace('"phase": 5', '"phase": NaN', 1), original[:-1], "[]", "null"):
            with self.subTest(content=content[:40]):
                self.fail_cli(content=content)


if __name__ == "__main__":
    unittest.main()
