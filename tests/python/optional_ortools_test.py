"""Public API retained by builds with and without optimized route planning."""

import pytest
import fields2cover as f2c


@pytest.mark.parametrize("name", [
    "RP_RoutePlannerBase", "planCovRoute", "planCovPath",
])
def test_optimized_api_availability(name):
    assert hasattr(f2c, name) == f2c.HAS_ORTOOLS


@pytest.mark.parametrize("name", [
    "RP_Boustrophedon", "RP_Snake", "RP_Spiral", "RP_CustomOrder",
    "PP_DubinsCurves", "PP_DubinsCurvesCC",
    "PP_ReedsSheppCurves", "PP_ReedsSheppCurvesHC", "PP_PathPlanning",
])
def test_classical_planners_remain_available(name):
    assert callable(getattr(f2c, name))
