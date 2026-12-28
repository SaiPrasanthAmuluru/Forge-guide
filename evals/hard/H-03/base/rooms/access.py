class NotAllowed(Exception):
    pass


def check_editor(user, booking):
    if booking.owner.id == user.id:
        return
    if user.manager and user.office_id == booking.room.office.id:
        return
    raise NotAllowed(f"{user.name} may not edit booking {booking.id}")
