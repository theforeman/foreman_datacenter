// Delete confirmation dialog shared by the plugin's objects (site, rack, device, ...).
// Uses the standard Bootstrap/PatternFly modal markup, like the dialogs of core Foreman.
function dcEscape(text) {
  return $('<div>').text(text === undefined ? '' : text).html();
}

$(document).on('click', '[id=init-modal]', function (event) {
  event.preventDefault();

  var data = $(this).data();
  var object_type = data.objecttype;
  var object_name = dcEscape(data.objectname);
  var object_id = data.objectid;
  var associated = dcEscape(data.associatedobjects);
  var token = $('meta[name=csrf-token]').attr('content');
  var type_label = String(object_type).replace(/_/g, ' ');

  var pathname = window.location.pathname;
  if (!(new RegExp('/' + object_id).test(pathname))) {
    pathname = pathname + '/' + object_id;
  }

  var body;
  if (object_type == 'device') {
    // Deleting a device only ever removes the device record of this plugin.
    // The Foreman host linked to it (if any) is never touched from here.
    body = '<p>This will delete the device <strong>' + object_name + '</strong> and its own ' +
      'interfaces, ports, bays and comments from the datacenter documentation.</p>' +
      '<p>The Foreman host linked to this device, if any, is <strong>not</strong> deleted.</p>';
  } else {
    // Ticked (default) keeps the associated objects; unticked deletes them as well.
    body = '<p>This will delete the ' + type_label + ' <strong>' + object_name + '</strong>.</p>' +
      '<div class="checkbox"><label>' +
      '<input type="checkbox" name="object_only" id="object_only" value="true" checked="checked"> ' +
      'Keep the associated objects ' + associated + ' (they are only unlinked from this ' + type_label + ')' +
      '</label></div>' +
      '<p class="text-danger">Untick the box to delete the associated objects as well.</p>';
    if (['site', 'rack', 'rack_group'].indexOf(object_type) !== -1) {
      body += '<p><a href="/datacenter/' + object_type + 's/' + object_id + '/move">' +
        'Move the associated objects to another ' + type_label + ' first</a></p>';
    }
  }
  body += '<p>This action cannot be undone.</p>';

  var $modal = $(
    '<div class="modal fade" id="dc-delete-modal" tabindex="-1" role="dialog" aria-labelledby="dc-delete-modal-label">' +
      '<div class="modal-dialog" role="document">' +
        '<div class="modal-content">' +
          '<div class="modal-header">' +
            '<button type="button" class="close" data-dismiss="modal" aria-label="Close">' +
              '<span aria-hidden="true">&times;</span></button>' +
            '<h4 class="modal-title" id="dc-delete-modal-label">Delete ' + type_label + ' ' + object_name + '?</h4>' +
          '</div>' +
          '<form action="' + pathname + '" accept-charset="UTF-8" method="post">' +
            '<input type="hidden" name="_method" value="delete">' +
            '<input type="hidden" name="authenticity_token" value="' + token + '">' +
            '<div class="modal-body">' + body + '</div>' +
            '<div class="modal-footer">' +
              '<button type="button" class="btn btn-default" data-dismiss="modal">Cancel</button>' +
              '<input type="submit" name="commit" value="Delete" class="btn btn-danger">' +
            '</div>' +
          '</form>' +
        '</div>' +
      '</div>' +
    '</div>'
  );

  $('body').append($modal);
  $modal.on('hidden.bs.modal', function () { $modal.remove(); });
  $modal.modal('show');
});
