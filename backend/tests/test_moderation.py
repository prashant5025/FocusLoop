from app.services import moderation


def test_heuristic_detects_crisis():
    res = moderation.moderate("sometimes I think about suicide")
    assert res.flagged is True
    assert res.crisis is True


def test_heuristic_passes_normal_text():
    res = moderation.moderate("I need to clean my room and pay rent")
    assert res.flagged is False
    assert res.crisis is False


def test_empty_text_is_safe():
    res = moderation.moderate("")
    assert res.flagged is False
