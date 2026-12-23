"
I hold one number for each package of an image, made from the compiled code of its methods and the definitions of its classes. Two images whose numbers are the same have the same code. A comment makes no difference.

A worker that was not copied from the image of the pool sends me when it joins, and the pool compares.

	DsCodePrints ofThisImage differencesWith: DsCodePrints ofThisImage		""none""

A package that only one of the images has is no difference: a worker needs no tools, and says so itself when it misses a class of a task.
"
Class {
	#name : 'DsCodePrints',
	#superclass : 'Object',
	#instVars : [
		'prints'
	],
	#category : 'Distributed-Workers',
	#package : 'Distributed',
	#tag : 'Workers'
}

{ #category : 'private' }
DsCodePrints class >> add: anInteger to: aPrint [
	"The order counts, and the result stays a small integer."

	^ (aPrint bitAnd: 16rFFFFFFFFFFFF) * 31 + (anInteger bitAnd: 16rFFFFFFFFFFFF) bitAnd: 16rFFFFFFFFFFFFFF
]

{ #category : 'private' }
DsCodePrints class >> definitionOf: aClass [

	^ String streamContents: [ :stream |
			  stream
				  print: aClass;
				  print: aClass superclass;
				  print: aClass classLayout class.
			  aClass slots do: [ :each | stream nextPutAll: each definitionString ].
			  aClass class slots do: [ :each | stream nextPutAll: each definitionString ] ]
]

{ #category : 'private' }
DsCodePrints class >> literalsOf: aMethod [
	"In the first literal of a method that calls a named primitive, the virtual machine writes where it found the primitive, after the two names."

	| namedPrimitive |
	namedPrimitive := 117.
	^ aMethod primitive = namedPrimitive
		  ifTrue: [ aMethod literals allButFirst copyWith: (aMethod literals first first: 2) ]
		  ifFalse: [ aMethod literals ]
]

{ #category : 'instance creation' }
DsCodePrints class >> ofPackages: packages [

	| prints |
	prints := Dictionary new.
	packages do: [ :each | prints at: each name asString put: (self printOf: each) ].
	^ self prints: prints
]

{ #category : 'instance creation' }
DsCodePrints class >> ofThisImage [
	"It takes some seconds: every method is read."

	^ self ofPackages: self packageOrganizer packages
]

{ #category : 'private' }
DsCodePrints class >> printOf: aPackage [
	"The order of the methods is not the same in two images: add."

	| sum |
	sum := 0.
	aPackage methods do: [ :each | sum := sum + (self printOfMethod: each) ].
	aPackage definedClasses do: [ :each | sum := sum + (self definitionOf: each) hash ].
	^ sum bitAnd: SmallInteger maxVal
]

{ #category : 'private' }
DsCodePrints class >> printOfCode: aCompiledCode literals: literals [

	^ literals inject: aCompiledCode bytecodes hash into: [ :sum :each | self add: (self printOfLiteral: each) to: sum ]
]

{ #category : 'private' }
DsCodePrints class >> printOfLiteral: anObject [
	"The hash of most objects is another one in each image."

	(anObject isString or: [ anObject isNumber or: [ anObject isCharacter ] ]) ifTrue: [ ^ anObject hash ].
	(anObject isKindOf: CompiledCode) ifTrue: [ ^ self printOfCode: anObject literals: anObject literals ].
	anObject isVariableBinding ifTrue: [ ^ anObject key asString hash ].
	anObject isArray ifTrue: [ ^ anObject inject: anObject size into: [ :sum :each | self add: (self printOfLiteral: each) to: sum ] ].
	^ anObject class name hash
]

{ #category : 'private' }
DsCodePrints class >> printOfMethod: aMethod [
	"The compiled code and not the source: an image may be used without the files that hold the sources. A method that calls a library is compiled again at its first call: take what was there before."

	| method |
	method := aMethod compiledMethod.
	method := method propertyAt: #ffiNonCompiledMethod ifAbsent: [ method ].
	^ self
		  add: (self printOfCode: method literals: (self literalsOf: method))
		  to: (self add: aMethod methodClass name hash to: (self add: aMethod selector hash to: aMethod pragmas size))
]

{ #category : 'instance creation' }
DsCodePrints class >> prints: aDictionary [

	^ self new
		  setPrints: aDictionary;
		  yourself
]

{ #category : 'comparing' }
DsCodePrints >> differencesWith: otherPrints [
	"Answer the names of the packages that both have and that differ."

	^ self differencesWith: otherPrints among: [ :name | true ]
]

{ #category : 'comparing' }
DsCodePrints >> differencesWith: otherPrints among: aBlock [
	"The block gets the name of a package and answers whether it counts."

	| others |
	others := otherPrints prints.
	^ (prints keys select: [ :each |
		   (others includesKey: each) and: [ (prints at: each) ~= (others at: each) and: [ aBlock value: each ] ] ]) asArray sorted
]

{ #category : 'accessing' }
DsCodePrints >> prints [
	"The name of each package -> its number."

	^ prints
]

{ #category : 'initialization' }
DsCodePrints >> setPrints: aDictionary [

	prints := aDictionary
]
