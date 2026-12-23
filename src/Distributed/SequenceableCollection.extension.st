Extension { #name : 'SequenceableCollection' }

{ #category : '*Distributed' }
SequenceableCollection >> distributedHash [

	^ self inject: self size into: [ :hash :each | (hash + each distributedHash) hashMultiply ]
]
