import React, { useEffect, useMemo, useState } from 'react';
import {
  Search,
  Filter,
  ShoppingBag,
  MapPin,
  Pencil,
  Trash2,
  Loader2,
  Plus,
  Mail,
  Phone,
  CheckCircle2,
  Upload,
  ShoppingCart,
} from 'lucide-react';
import { toast } from 'sonner';

import { useLanguage } from '@/lib/LanguageContext';
import { useAuth } from '@/lib/AuthContext';
import { marketAPI, userAPI, MarketListingDTO } from '@/lib/apiService';
import {
  AlertDialog,
  AlertDialogAction,
  AlertDialogCancel,
  AlertDialogContent,
  AlertDialogDescription,
  AlertDialogFooter,
  AlertDialogHeader,
  AlertDialogTitle,
} from '@/components/ui/alert-dialog';
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from '@/components/ui/dialog';

type ListingType = 'ANIMAL' | 'PRODUCE' | 'INPUT';
type ViewMode = 'all' | 'mine' | 'nearby';

interface ListingFormState {
  title: string;
  description: string;
  unitPrice: string;
  quantity: string;
  location: string;
  type: ListingType;
  imageUrl: string;
}

const categoryConfig: Record<ListingType, { label: string; hint: string; placeholder: string }> = {
  ANIMAL: {
    label: 'Livestock',
    hint: 'Cows, goats, pigs, chickens for sale',
    placeholder: 'e.g. Healthy Friesian cow',
  },
  PRODUCE: {
    label: 'Farm Produce',
    hint: 'Milk, eggs, honey, vegetables, fruits',
    placeholder: 'e.g. Fresh cow milk',
  },
  INPUT: {
    label: 'Farm Inputs',
    hint: 'Feed, seeds, fertilizer, equipment',
    placeholder: 'e.g. Dairy cattle feed',
  },
};

const statusLabels: Record<string, string> = {
  ACTIVE: 'Available',
  SOLD: 'Sold',
  EXPIRED: 'Expired',
};

const emptyForm = (location = '', type: ListingType = 'PRODUCE'): ListingFormState => ({
  title: '',
  description: '',
  unitPrice: '',
  quantity: '1',
  location,
  type,
  imageUrl: '',
});

const calcTotal = (unitPrice: string, quantity: string) => {
  const unit = Number(unitPrice) || 0;
  const qty = Number(quantity) || 0;
  return unit * qty;
};

export const MarketListingsGrid: React.FC = () => {
  const { t } = useLanguage();
  const { user } = useAuth();
  const [viewMode, setViewMode] = useState<ViewMode>('all');
  const [filterType, setFilterType] = useState<string>('ALL');
  const [searchQuery, setSearchQuery] = useState('');
  const [listings, setListings] = useState<MarketListingDTO[]>([]);
  const [userProfile, setUserProfile] = useState<{ district?: string; sector?: string; phone?: string }>({});
  const [isLoading, setIsLoading] = useState(false);
  const [pageError, setPageError] = useState('');
  const [isFormOpen, setIsFormOpen] = useState(false);
  const [isSubmitting, setIsSubmitting] = useState(false);
  const [editingListing, setEditingListing] = useState<MarketListingDTO | null>(null);
  const [listingToDelete, setListingToDelete] = useState<MarketListingDTO | null>(null);
  const [listingToBuy, setListingToBuy] = useState<MarketListingDTO | null>(null);
  const [buyQuantity, setBuyQuantity] = useState('1');
  const [formState, setFormState] = useState<ListingFormState>(emptyForm());
  const [imageFile, setImageFile] = useState<File | null>(null);
  const [imagePreview, setImagePreview] = useState<string | null>(null);

  const defaultLocation = useMemo(() => {
    if (userProfile.sector && userProfile.district) {
      return `${userProfile.sector}, ${userProfile.district}`;
    }
    return userProfile.sector || userProfile.district || '';
  }, [userProfile]);

  useEffect(() => {
    void loadProfile();
  }, [user?.id]);

  useEffect(() => {
    void loadListings();
  }, [viewMode, user?.id]);

  const loadProfile = async () => {
    if (!user?.id) return;
    try {
      const profile = await userAPI.getUserById(user.id);
      setUserProfile({
        district: profile.district,
        sector: profile.sector,
        phone: profile.phone,
      });
    } catch {
      // Non-blocking — location can still be typed manually
    }
  };

  const loadListings = async () => {
    setIsLoading(true);
    setPageError('');

    try {
      if (viewMode === 'mine' && user?.id) {
        const data = await marketAPI.getMyListings(user.id);
        setListings(data);
      } else {
        const data = await marketAPI.getListings({ status: 'ACTIVE' });
        setListings(data);
      }
    } catch (error) {
      const message = error instanceof Error ? error.message : 'Failed to load listings';
      setPageError(message);
    } finally {
      setIsLoading(false);
    }
  };

  const resetImageSelection = () => {
    if (imagePreview?.startsWith('blob:')) {
      URL.revokeObjectURL(imagePreview);
    }
    setImageFile(null);
    setImagePreview(null);
    setFormState((prev) => ({ ...prev, imageUrl: '' }));
  };

  const openCreateModal = () => {
    setEditingListing(null);
    resetImageSelection();
    setFormState(emptyForm(defaultLocation));
    setIsFormOpen(true);
  };

  const openEditModal = (listing: MarketListingDTO) => {
    setEditingListing(listing);
    resetImageSelection();
    const type = (listing.type as ListingType) || 'PRODUCE';
    setFormState({
      title: listing.title || '',
      description: listing.description || '',
      unitPrice: listing.unitPrice != null ? String(listing.unitPrice) : String(listing.price || ''),
      quantity: String(listing.quantityAvailable ?? listing.initialQuantity ?? 1),
      location: listing.location || defaultLocation,
      type,
      imageUrl: listing.imageUrl || '',
    });
    if (listing.imageUrl) {
      setImagePreview(listing.imageUrl);
    }
    setIsFormOpen(true);
  };

  const closeForm = () => {
    if (isSubmitting) return;
    setIsFormOpen(false);
    setEditingListing(null);
    resetImageSelection();
    setFormState(emptyForm(defaultLocation));
  };

  const handleCategoryChange = (type: ListingType) => {
    setFormState((prev) => ({ ...prev, type }));
  };

  const handleImageSelect = (event: React.ChangeEvent<HTMLInputElement>) => {
    const file = event.target.files?.[0];
    if (!file) return;

    if (!file.type.startsWith('image/')) {
      toast.error('Please choose an image file');
      return;
    }

    if (file.size > 5 * 1024 * 1024) {
      toast.error('Image must be 5 MB or smaller');
      return;
    }

    if (imagePreview?.startsWith('blob:')) {
      URL.revokeObjectURL(imagePreview);
    }

    setImageFile(file);
    setImagePreview(URL.createObjectURL(file));
  };

  const handleSaveListing = async (event: React.FormEvent<HTMLFormElement>) => {
    event.preventDefault();

    if (!user?.id) {
      toast.error('Please sign in to list an item.');
      return;
    }

    if (!formState.description.trim()) {
      toast.error('Please add a description for buyers.');
      return;
    }

    const qty = parseInt(formState.quantity, 10);
    if (!qty || qty < 1) {
      toast.error('Quantity must be at least 1');
      return;
    }

    setIsSubmitting(true);
    setPageError('');

    try {
      let imageUrl = formState.imageUrl.trim() || undefined;
      if (imageFile) {
        imageUrl = await marketAPI.uploadListingImage(imageFile);
      }

      const payload = {
        title: formState.title.trim(),
        description: formState.description.trim(),
        unitPrice: Number(formState.unitPrice),
        quantityAvailable: qty,
        location: (formState.location.trim() || defaultLocation).trim(),
        type: formState.type,
        imageUrl,
        sellerId: user.id,
        status: editingListing?.status || 'ACTIVE',
      };

      if (editingListing?.id) {
        await marketAPI.updateListing(editingListing.id, payload);
        toast.success('Listing updated');
      } else {
        await marketAPI.createListing(payload);
        toast.success('Your item is now listed on the marketplace');
      }

      closeForm();
      await loadListings();
    } catch (error) {
      const message = error instanceof Error ? error.message : 'Failed to save listing';
      setPageError(message);
      toast.error(message);
    } finally {
      setIsSubmitting(false);
    }
  };

  const handlePurchase = async () => {
    if (!listingToBuy?.id || !user?.id) return;

    const qty = parseInt(buyQuantity, 10);
    if (!qty || qty < 1) {
      toast.error('Enter a valid quantity');
      return;
    }

    const available = listingToBuy.quantityAvailable ?? 0;
    if (qty > available) {
      toast.error(`Only ${available} unit(s) available`);
      return;
    }

    setIsSubmitting(true);
    try {
      const updated = await marketAPI.purchaseListing(listingToBuy.id, qty, user.id);
      toast.success(
        updated.status === 'SOLD'
          ? `Purchase recorded. Listing is now sold out.`
          : `Purchase recorded. ${updated.quantityAvailable} unit(s) left.`,
      );
      setListingToBuy(null);
      setBuyQuantity('1');
      await loadListings();
    } catch (error) {
      toast.error(error instanceof Error ? error.message : 'Purchase failed');
    } finally {
      setIsSubmitting(false);
    }
  };

  const handleMarkSold = async (listing: MarketListingDTO) => {
    if (!listing.id) return;
    try {
      await marketAPI.markAsSold(listing.id);
      toast.success('Marked as sold');
      await loadListings();
    } catch (error) {
      toast.error(error instanceof Error ? error.message : 'Failed to update listing');
    }
  };

  const handleDeleteListing = async () => {
    if (!listingToDelete?.id) return;

    setIsSubmitting(true);
    setPageError('');

    try {
      await marketAPI.deleteListing(listingToDelete.id);
      setListingToDelete(null);
      toast.success('Listing removed');
      await loadListings();
    } catch (error) {
      const message = error instanceof Error ? error.message : 'Failed to delete listing';
      setPageError(message);
      toast.error(message);
    } finally {
      setIsSubmitting(false);
    }
  };

  const isNearby = (listing: MarketListingDTO) => {
    if (!userProfile.district && !userProfile.sector) return true;
    const haystack = [
      listing.location,
      listing.sellerDistrict,
      listing.sellerSector,
    ]
      .filter(Boolean)
      .join(' ')
      .toLowerCase();

    const districtMatch = userProfile.district
      ? haystack.includes(userProfile.district.toLowerCase())
      : false;
    const sectorMatch = userProfile.sector
      ? haystack.includes(userProfile.sector.toLowerCase())
      : false;

    return districtMatch || sectorMatch;
  };

  const filteredListings = listings.filter((listing) => {
    const title = listing.title?.toLowerCase() || '';
    const description = listing.description?.toLowerCase() || '';
    const location = listing.location?.toLowerCase() || '';
    const sellerName = listing.sellerName?.toLowerCase() || '';
    const matchesSearch =
      title.includes(searchQuery.toLowerCase()) ||
      description.includes(searchQuery.toLowerCase()) ||
      location.includes(searchQuery.toLowerCase()) ||
      sellerName.includes(searchQuery.toLowerCase());
    const matchesType = filterType === 'ALL' || listing.type === filterType;
    const matchesView = viewMode !== 'nearby' || isNearby(listing);
    return matchesSearch && matchesType && matchesView;
  });

  const subtitle =
    user?.role === 'farmer'
      ? 'Buy and sell livestock, milk, eggs, feed, and other farm products in your area.'
      : 'Browse farm products and supplies listed by farmers and suppliers.';

  return (
    <div className="max-w-7xl mx-auto p-6 space-y-8">
      <div className="flex flex-col md:flex-row md:items-center justify-between gap-4">
        <div>
          <h1 className="text-4xl font-bold text-foreground">{t('marketplace') || 'Marketplace'}</h1>
          <p className="text-muted-foreground mt-1 max-w-2xl">{subtitle}</p>
        </div>
        <button
          onClick={openCreateModal}
          className="inline-flex items-center gap-2 px-6 py-3 rounded-lg bg-green-600 text-white font-semibold hover:bg-green-700 transition-all shadow-sm"
        >
          <Plus className="h-5 w-5" />
          {user?.role === 'farmer' ? 'Sell Something' : 'List Item'}
        </button>
      </div>

      {/* What farmers can sell — quick guide */}
      {user?.role === 'farmer' && (
        <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
          {(Object.keys(categoryConfig) as ListingType[]).map((key) => (
            <div key={key} className="rounded-xl border border-green-100 bg-green-50/60 p-4">
              <p className="font-semibold text-green-900">{categoryConfig[key].label}</p>
              <p className="text-sm text-green-800 mt-1">{categoryConfig[key].hint}</p>
            </div>
          ))}
        </div>
      )}

      <div className="flex flex-wrap gap-2">
        {([
          ['all', 'Browse All'],
          ['nearby', 'Near My Area'],
          ['mine', 'My Listings'],
        ] as const).map(([mode, label]) => (
          <button
            key={mode}
            onClick={() => setViewMode(mode)}
            className={`px-4 py-2 rounded-lg text-sm font-medium transition-all ${
              viewMode === mode
                ? 'bg-primary text-white'
                : 'bg-gray-100 text-foreground hover:bg-gray-200'
            }`}
          >
            {label}
          </button>
        ))}
      </div>

      <div className="bg-white p-4 rounded-xl border border-gray-200 shadow-sm flex flex-col md:flex-row gap-4 items-center justify-between">
        <div className="relative flex-1 w-full md:max-w-md">
          <Search className="absolute left-3 top-2.5 h-5 w-5 text-gray-400" />
          <input
            type="text"
            placeholder="Search milk, cows, feed, location..."
            value={searchQuery}
            onChange={(e) => setSearchQuery(e.target.value)}
            className="w-full pl-10 pr-4 py-2 border border-gray-300 rounded-lg focus:ring-2 focus:ring-green-600 focus:border-transparent"
          />
        </div>

        <div className="flex gap-2 w-full md:w-auto">
          <div className="relative flex-1 md:flex-none">
            <Filter className="absolute left-3 top-2.5 h-4 w-4 text-gray-500" />
            <select
              value={filterType}
              onChange={(e) => setFilterType(e.target.value)}
              className="w-full md:w-48 pl-10 pr-8 py-2 border border-gray-300 rounded-lg focus:ring-2 focus:ring-green-600 focus:border-transparent appearance-none bg-white"
            >
              <option value="ALL">All Categories</option>
              <option value="ANIMAL">Livestock</option>
              <option value="PRODUCE">Farm Produce</option>
              <option value="INPUT">Farm Inputs</option>
            </select>
          </div>
        </div>
      </div>

      {pageError && (
        <div className="rounded-xl border border-red-200 bg-red-50 px-4 py-3 text-sm text-red-700">
          {pageError}
        </div>
      )}

      {isLoading ? (
        <div className="flex items-center justify-center py-24 text-gray-500">
          <Loader2 className="mr-2 h-5 w-5 animate-spin" />
          Loading listings...
        </div>
      ) : (
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
          {filteredListings.length > 0 ? (
            filteredListings.map((listing) => {
              const type = (listing.type as ListingType) || 'PRODUCE';
              const category = categoryConfig[type]?.label || listing.type;
              const canManageListing =
                Boolean(user?.id) &&
                (user?.role === 'admin' || user?.id === listing.sellerId);
              const isOwnListing = user?.id === listing.sellerId;
              const hasImage = Boolean(listing.imageUrl?.trim());
              const isSold = listing.status === 'SOLD';

              return (
                <div
                  key={listing.id}
                  className={`group bg-white rounded-xl shadow-sm border overflow-hidden hover:shadow-lg transition-all duration-300 flex flex-col h-full ${
                    isSold ? 'border-gray-200 opacity-80' : 'border-gray-100'
                  }`}
                >
                  <div className="relative h-48 overflow-hidden bg-gray-100">
                    {hasImage ? (
                      <img
                        src={listing.imageUrl}
                        alt={listing.title}
                        className="w-full h-full object-cover transform group-hover:scale-110 transition-transform duration-500"
                      />
                    ) : (
                      <div className="flex h-full w-full items-center justify-center bg-gradient-to-br from-green-50 via-white to-amber-50 text-gray-500">
                        <div className="text-center">
                          <ShoppingBag className="mx-auto mb-2 h-10 w-10 text-gray-300" />
                          <p className="text-sm font-medium">{category}</p>
                        </div>
                      </div>
                    )}
                    <div className="absolute top-3 left-3 flex gap-2">
                      <span className="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-white/90 text-gray-800 shadow-sm backdrop-blur">
                        {category}
                      </span>
                      {listing.status && listing.status !== 'ACTIVE' && (
                        <span className="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-gray-900 text-white shadow-sm backdrop-blur">
                          {statusLabels[listing.status] || listing.status}
                        </span>
                      )}
                    </div>
                  </div>

                  <div className="p-5 flex-1 flex flex-col">
                    <h3 className="text-lg font-bold text-gray-900 mb-1 group-hover:text-green-600 transition-colors line-clamp-1">
                      {listing.title}
                    </h3>

                    {listing.quantityAvailable != null && listing.status === 'ACTIVE' && (
                      <p className="text-xs font-medium text-green-700 mb-1">
                        {listing.quantityAvailable} available
                        {listing.initialQuantity != null && listing.initialQuantity !== listing.quantityAvailable
                          ? ` (of ${listing.initialQuantity})`
                          : ''}
                      </p>
                    )}

                    <p className="text-sm text-gray-600 line-clamp-2 min-h-[2.5rem]">
                      {listing.description}
                    </p>

                    <div className="flex items-center text-sm text-gray-500 mt-3 mb-4">
                      <MapPin className="w-4 h-4 mr-1 text-gray-400 flex-shrink-0" />
                      {listing.location || listing.sellerSector || 'Location not set'}
                    </div>

                    <div className="mt-auto pt-4 border-t border-gray-50 flex items-end justify-between gap-3">
                      <div>
                        <p className="text-2xl font-bold text-green-600">
                          {(Number(listing.price) || 0).toLocaleString()}{' '}
                          <span className="text-sm font-medium text-gray-500">RWF</span>
                        </p>
                        <p className="text-xs text-gray-400 mt-1">
                          {isOwnListing ? 'Your listing' : `By ${listing.sellerName || 'Farmer'}`}
                        </p>
                      </div>

                      <div className="flex flex-col items-end gap-2">
                        <div className="flex items-center gap-2">
                          {canManageListing && listing.status === 'ACTIVE' && (
                            <button
                              type="button"
                              onClick={() => handleMarkSold(listing)}
                              className="inline-flex items-center gap-1 rounded-lg border border-green-200 px-2 py-1.5 text-xs font-medium text-green-700 hover:bg-green-50"
                              title="Mark as sold"
                            >
                              <CheckCircle2 className="h-3.5 w-3.5" />
                              Sold
                            </button>
                          )}
                          {canManageListing && (
                            <>
                              <button
                                type="button"
                                onClick={() => openEditModal(listing)}
                                className="inline-flex items-center justify-center rounded-lg border border-gray-200 px-2 py-1.5 text-sm text-gray-700 hover:bg-gray-50"
                                title="Edit listing"
                              >
                                <Pencil className="h-4 w-4" />
                              </button>
                              <button
                                type="button"
                                onClick={() => setListingToDelete(listing)}
                                className="inline-flex items-center justify-center rounded-lg border border-red-200 px-2 py-1.5 text-sm text-red-600 hover:bg-red-50"
                                title="Delete listing"
                              >
                                <Trash2 className="h-4 w-4" />
                              </button>
                            </>
                          )}
                        </div>

                        {!isOwnListing && listing.status === 'ACTIVE' && (listing.quantityAvailable ?? 0) > 0 && (
                          <div className="flex flex-wrap gap-2 justify-end">
                            <button
                              type="button"
                              onClick={() => {
                                setListingToBuy(listing);
                                setBuyQuantity('1');
                              }}
                              className="inline-flex items-center gap-1 px-3 py-1.5 bg-primary text-white text-xs font-medium rounded-lg hover:bg-primary/90"
                            >
                              <ShoppingCart className="h-3.5 w-3.5" />
                              Buy
                            </button>
                            {listing.sellerPhone && (
                              <a
                                href={`tel:${listing.sellerPhone}`}
                                className="inline-flex items-center gap-1 px-3 py-1.5 bg-green-600 text-white text-xs font-medium rounded-lg hover:bg-green-700"
                              >
                                <Phone className="h-3.5 w-3.5" />
                                Call
                              </a>
                            )}
                            {listing.sellerEmail && (
                              <a
                                href={`mailto:${listing.sellerEmail}?subject=${encodeURIComponent(`Interested in: ${listing.title}`)}`}
                                className="inline-flex items-center gap-1 px-3 py-1.5 bg-gray-900 text-white text-xs font-medium rounded-lg hover:bg-gray-800"
                              >
                                <Mail className="h-3.5 w-3.5" />
                                Email
                              </a>
                            )}
                          </div>
                        )}
                      </div>
                    </div>
                  </div>
                </div>
              );
            })
          ) : (
            <div className="col-span-full text-center py-12">
              <div className="w-16 h-16 bg-gray-100 rounded-full flex items-center justify-center mx-auto mb-4">
                <ShoppingBag className="h-8 w-8 text-gray-400" />
              </div>
              <h3 className="text-lg font-medium text-gray-900">
                {viewMode === 'mine' ? 'You have no listings yet' : 'No listings found'}
              </h3>
              <p className="text-gray-500 max-w-sm mx-auto mt-2">
                {viewMode === 'mine'
                  ? 'Start selling your farm products — milk, eggs, animals, or feed.'
                  : 'Try another search, or be the first to list something in your area.'}
              </p>
              <button
                type="button"
                onClick={openCreateModal}
                className="mt-6 inline-flex items-center gap-2 px-5 py-3 rounded-lg bg-green-600 text-white font-semibold hover:bg-green-700 transition-colors"
              >
                <Plus className="h-4 w-4" />
                {user?.role === 'farmer' ? 'Sell Something' : 'Create Listing'}
              </button>
            </div>
          )}
        </div>
      )}

      <Dialog open={isFormOpen} onOpenChange={(open) => !open && closeForm()}>
        <DialogContent className="sm:max-w-2xl max-h-[90vh] overflow-y-auto">
          <DialogHeader>
            <DialogTitle>{editingListing ? 'Edit Listing' : 'Sell on Marketplace'}</DialogTitle>
            <DialogDescription>
              {user?.role === 'farmer'
                ? 'List animals, milk, eggs, vegetables, or farm supplies for other farmers and buyers.'
                : 'Create a listing that farmers and buyers can find in the marketplace.'}
            </DialogDescription>
          </DialogHeader>

          <form className="space-y-4" onSubmit={handleSaveListing}>
            <div className="grid gap-4 md:grid-cols-2">
              <div className="space-y-2">
                <label className="text-sm font-medium text-gray-700">What are you selling?</label>
                <input
                  value={formState.title}
                  onChange={(e) => setFormState({ ...formState, title: e.target.value })}
                  className="w-full rounded-lg border border-gray-300 px-3 py-2 focus:border-green-600 focus:outline-none focus:ring-2 focus:ring-green-600/20"
                  placeholder={categoryConfig[formState.type].placeholder}
                  required
                />
              </div>

              <div className="space-y-2">
                <label className="text-sm font-medium text-gray-700">Category</label>
                <select
                  value={formState.type}
                  onChange={(e) => handleCategoryChange(e.target.value as ListingType)}
                  className="w-full rounded-lg border border-gray-300 px-3 py-2 focus:border-green-600 focus:outline-none focus:ring-2 focus:ring-green-600/20 bg-white"
                >
                  {(Object.keys(categoryConfig) as ListingType[]).map((key) => (
                    <option key={key} value={key}>
                      {categoryConfig[key].label}
                    </option>
                  ))}
                </select>
                <p className="text-xs text-gray-500">{categoryConfig[formState.type].hint}</p>
              </div>
            </div>

            <div className="grid gap-4 md:grid-cols-3">
              <div className="space-y-2">
                <label className="text-sm font-medium text-gray-700">Unit Price (RWF)</label>
                <input
                  type="number"
                  min="1"
                  step="1"
                  value={formState.unitPrice}
                  onChange={(e) => setFormState({ ...formState, unitPrice: e.target.value })}
                  className="w-full rounded-lg border border-gray-300 px-3 py-2 focus:border-green-600 focus:outline-none focus:ring-2 focus:ring-green-600/20"
                  placeholder="5000"
                  required
                />
              </div>

              <div className="space-y-2">
                <label className="text-sm font-medium text-gray-700">Quantity</label>
                <input
                  type="number"
                  min="1"
                  step="1"
                  value={formState.quantity}
                  onChange={(e) => setFormState({ ...formState, quantity: e.target.value })}
                  className="w-full rounded-lg border border-gray-300 px-3 py-2"
                  placeholder="1"
                  required
                />
              </div>

              <div className="space-y-2">
                <label className="text-sm font-medium text-gray-700">Total Price (RWF)</label>
                <div className="w-full rounded-lg border border-gray-200 bg-gray-50 px-3 py-2 text-lg font-semibold text-green-700">
                  {calcTotal(formState.unitPrice, formState.quantity).toLocaleString()}
                </div>
                <p className="text-xs text-gray-500">Unit price × quantity</p>
              </div>
            </div>

            <div className="space-y-2">
              <label className="text-sm font-medium text-gray-700">Location</label>
              <input
                value={formState.location}
                onChange={(e) => setFormState({ ...formState, location: e.target.value })}
                className="w-full rounded-lg border border-gray-300 px-3 py-2 focus:border-green-600 focus:outline-none focus:ring-2 focus:ring-green-600/20"
                placeholder={defaultLocation || 'Sector, District'}
                required
              />
              {defaultLocation && (
                <p className="text-xs text-gray-500">
                  Pre-filled from your profile. Buyers will see this on your listing.
                </p>
              )}
            </div>

            <div className="space-y-2">
              <label className="text-sm font-medium text-gray-700">Description</label>
              <textarea
                value={formState.description}
                onChange={(e) => setFormState({ ...formState, description: e.target.value })}
                rows={4}
                className="w-full rounded-lg border border-gray-300 px-3 py-2 focus:border-green-600 focus:outline-none focus:ring-2 focus:ring-green-600/20"
                placeholder="Describe quality, availability, pickup details, and how buyers can reach you."
                required
              />
            </div>

            <div className="space-y-2">
              <label className="text-sm font-medium text-gray-700">Photo (optional)</label>
              <label className="flex cursor-pointer flex-col items-center justify-center rounded-lg border border-dashed border-gray-300 bg-gray-50 px-4 py-6 hover:bg-gray-100 transition-colors">
                <Upload className="mb-2 h-8 w-8 text-gray-400" />
                <span className="text-sm font-medium text-gray-700">Click to upload a photo</span>
                <span className="text-xs text-gray-500 mt-1">JPG, PNG or WEBP — max 5 MB</span>
                <input
                  type="file"
                  accept="image/*"
                  className="hidden"
                  onChange={handleImageSelect}
                />
              </label>
              {imagePreview && (
                <div className="space-y-2">
                  <img
                    src={imagePreview}
                    alt="Listing preview"
                    className="h-40 w-full rounded-md object-cover border"
                  />
                  <button
                    type="button"
                    onClick={resetImageSelection}
                    className="text-xs text-red-600 hover:underline"
                  >
                    Remove photo
                  </button>
                </div>
              )}
            </div>

            <DialogFooter>
              <button
                type="button"
                onClick={closeForm}
                className="rounded-lg border border-gray-300 px-4 py-2 text-sm font-medium text-gray-700 hover:bg-gray-50"
                disabled={isSubmitting}
              >
                Cancel
              </button>
              <button
                type="submit"
                className="inline-flex items-center gap-2 rounded-lg bg-green-600 px-4 py-2 text-sm font-semibold text-white hover:bg-green-700 disabled:opacity-70"
                disabled={isSubmitting}
              >
                {isSubmitting && <Loader2 className="h-4 w-4 animate-spin" />}
                {editingListing ? 'Update Listing' : 'Publish Listing'}
              </button>
            </DialogFooter>
          </form>
        </DialogContent>
      </Dialog>

      <AlertDialog open={!!listingToBuy} onOpenChange={(open) => !open && setListingToBuy(null)}>
        <AlertDialogContent>
          <AlertDialogHeader>
            <AlertDialogTitle>Buy {listingToBuy?.title}</AlertDialogTitle>
            <AlertDialogDescription>
              Unit price: {(Number(listingToBuy?.unitPrice) || 0).toLocaleString()} RWF.
              {' '}{listingToBuy?.quantityAvailable ?? 0} unit(s) available.
            </AlertDialogDescription>
          </AlertDialogHeader>
          <div className="py-2">
            <label className="block text-sm font-medium text-gray-700 mb-1">How many do you want?</label>
            <input
              type="number"
              min={1}
              max={listingToBuy?.quantityAvailable ?? 1}
              value={buyQuantity}
              onChange={(e) => setBuyQuantity(e.target.value)}
              className="w-full rounded-lg border border-gray-300 px-3 py-2"
            />
            <p className="text-sm font-semibold text-green-700 mt-3">
              Total:{' '}
              {(
                (Number(listingToBuy?.unitPrice) || 0) * (parseInt(buyQuantity, 10) || 0)
              ).toLocaleString()}{' '}
              RWF
            </p>
          </div>
          <AlertDialogFooter>
            <AlertDialogCancel disabled={isSubmitting}>Cancel</AlertDialogCancel>
            <AlertDialogAction
              onClick={(e) => {
                e.preventDefault();
                void handlePurchase();
              }}
              className="bg-green-600 hover:bg-green-700"
              disabled={isSubmitting}
            >
              {isSubmitting ? 'Processing...' : 'Confirm Purchase'}
            </AlertDialogAction>
          </AlertDialogFooter>
        </AlertDialogContent>
      </AlertDialog>

      <AlertDialog open={!!listingToDelete} onOpenChange={(open) => !open && setListingToDelete(null)}>
        <AlertDialogContent>
          <AlertDialogHeader>
            <AlertDialogTitle>Delete listing?</AlertDialogTitle>
            <AlertDialogDescription>
              This removes your listing from the marketplace.
            </AlertDialogDescription>
          </AlertDialogHeader>
          <AlertDialogFooter>
            <AlertDialogCancel disabled={isSubmitting}>Cancel</AlertDialogCancel>
            <AlertDialogAction
              onClick={handleDeleteListing}
              className="bg-red-600 hover:bg-red-700"
              disabled={isSubmitting}
            >
              {isSubmitting ? 'Deleting...' : 'Delete'}
            </AlertDialogAction>
          </AlertDialogFooter>
        </AlertDialogContent>
      </AlertDialog>
    </div>
  );
};
