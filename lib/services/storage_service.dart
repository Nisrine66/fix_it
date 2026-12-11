/// Service de stockage Supabase Storage (téléversement et récupération des photos de profil et pièces jointes).
///
/// L'upload vers Supabase Storage est volontairement désactivé à ce stade :
/// le champ `photo_profil` reste optionnel (`null`) lors de l'inscription.
class StorageService {
  const StorageService._();
}
